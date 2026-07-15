from datetime import date, datetime, timezone
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Response, status
from fpdf import FPDF
from sqlalchemy.orm import Session

from app.api_deps import get_current_user, get_current_user_from_header_or_query
from app.db.models import LancamentoFinanceiro, Usuario
from app.db.session import get_db
from app.schemas import (
    FinanceSummaryOut,
    LancamentoFinanceiroIn,
    LancamentoFinanceiroOut,
    LancamentoFinanceiroUpdate,
)

router = APIRouter()


def _resolve_capitulo(current_user: Usuario, capitulo_id: UUID | None) -> UUID | None:
    """Resolve qual capítulo usar nas consultas financeiras.

    Membros/Mestres sempre usam o próprio capítulo. Administradores sem
    capítulo fixo (ex.: a conta principal) podem escolher qual capítulo
    consultar via `?capitulo_id=`; se não escolherem, não há capítulo
    resolvido (`None`) e cabe ao endpoint decidir se isso é um erro ou uma
    lista vazia.
    """
    if capitulo_id is not None and current_user.perfil_acesso == "admin":
        return capitulo_id
    return current_user.capitulo_id


def _require_capitulo(current_user: Usuario, capitulo_id: UUID | None = None) -> UUID:
    resolved = _resolve_capitulo(current_user, capitulo_id)
    if resolved is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Selecione um capítulo para continuar",
        )
    return resolved


@router.get("/entries", response_model=list[LancamentoFinanceiroOut])
def list_entries(
    capitulo_id: UUID | None = None,
    tipo: str | None = None,
    categoria: str | None = None,
    evento_id: UUID | None = None,
    status_: str | None = None,
    data_inicio: date | None = None,
    data_fim: date | None = None,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    resolved_capitulo_id = _resolve_capitulo(current_user, capitulo_id)
    if resolved_capitulo_id is None:
        return []

    query = db.query(LancamentoFinanceiro).filter(
        LancamentoFinanceiro.capitulo_id == resolved_capitulo_id
    )
    if tipo:
        query = query.filter(LancamentoFinanceiro.tipo == tipo)
    if categoria:
        query = query.filter(LancamentoFinanceiro.categoria == categoria)
    if evento_id:
        query = query.filter(LancamentoFinanceiro.evento_id == evento_id)
    if status_:
        query = query.filter(LancamentoFinanceiro.status == status_)
    if data_inicio:
        query = query.filter(LancamentoFinanceiro.data_vencimento >= data_inicio)
    if data_fim:
        query = query.filter(LancamentoFinanceiro.data_vencimento <= data_fim)
    return query.order_by(LancamentoFinanceiro.data_vencimento.desc()).all()


@router.get("/summary", response_model=FinanceSummaryOut)
def get_summary(
    capitulo_id: UUID | None = None,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    resolved_capitulo_id = _resolve_capitulo(current_user, capitulo_id)
    if resolved_capitulo_id is None:
        return FinanceSummaryOut(
            total_receitas=0, total_despesas=0, saldo=0, total_a_pagar=0, total_a_receber=0
        )

    entries = (
        db.query(LancamentoFinanceiro)
        .filter(LancamentoFinanceiro.capitulo_id == resolved_capitulo_id)
        .all()
    )

    total_receitas = sum(e.valor for e in entries if e.tipo == "receita" and e.status == "recebido")
    total_despesas = sum(e.valor for e in entries if e.tipo == "despesa" and e.status == "pago")
    total_a_receber = sum(e.valor for e in entries if e.tipo == "receita" and e.status == "pendente")
    total_a_pagar = sum(e.valor for e in entries if e.tipo == "despesa" and e.status == "pendente")

    return FinanceSummaryOut(
        total_receitas=total_receitas,
        total_despesas=total_despesas,
        saldo=total_receitas - total_despesas,
        total_a_pagar=total_a_pagar,
        total_a_receber=total_a_receber,
    )


@router.post("/entries", response_model=LancamentoFinanceiroOut, status_code=status.HTTP_201_CREATED)
def create_entry(
    payload: LancamentoFinanceiroIn,
    capitulo_id: UUID | None = None,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    resolved_capitulo_id = _require_capitulo(current_user, capitulo_id)
    if payload.tipo not in ("receita", "despesa"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Tipo deve ser 'receita' ou 'despesa'",
        )

    entry = LancamentoFinanceiro(
        capitulo_id=resolved_capitulo_id,
        evento_id=payload.evento_id,
        criado_por_id=current_user.id,
        tipo=payload.tipo,
        categoria=payload.categoria,
        descricao=payload.descricao,
        valor=payload.valor,
        data_vencimento=payload.data_vencimento,
        comprovante_url=payload.comprovante_url,
        status="pendente",
    )
    db.add(entry)
    db.commit()
    db.refresh(entry)
    return entry


@router.patch("/entries/{entry_id}", response_model=LancamentoFinanceiroOut)
def update_entry_status(
    entry_id: UUID,
    payload: LancamentoFinanceiroUpdate,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    entry = db.get(LancamentoFinanceiro, entry_id)
    if entry is None or not _pode_acessar_lancamento(current_user, entry):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Lançamento não encontrado")

    if payload.status not in ("pendente", "pago", "recebido"):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Status inválido")

    entry.status = payload.status
    entry.data_pagamento = datetime.now(timezone.utc) if payload.status in ("pago", "recebido") else None
    db.commit()
    db.refresh(entry)
    return entry


@router.delete("/entries/{entry_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_entry(
    entry_id: UUID,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
):
    entry = db.get(LancamentoFinanceiro, entry_id)
    if entry is None or not _pode_acessar_lancamento(current_user, entry):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Lançamento não encontrado")
    db.delete(entry)
    db.commit()


@router.get("/entries/{entry_id}/receipt")
def get_receipt(
    entry_id: UUID,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user_from_header_or_query),
):
    entry = db.get(LancamentoFinanceiro, entry_id)
    if entry is None or not _pode_acessar_lancamento(current_user, entry):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Lançamento não encontrado")
    if entry.status not in ("pago", "recebido"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Recibo só pode ser emitido para lançamentos pagos/recebidos",
        )

    pdf = FPDF()
    pdf.add_page()
    pdf.set_font("Helvetica", "B", 16)
    pdf.set_x(pdf.l_margin)
    pdf.cell(pdf.epw, 12, "Recibo - Conecta DeMolay", align="C")
    pdf.ln(16)
    pdf.set_font("Helvetica", "", 12)

    tipo_label = "Recebimento" if entry.tipo == "receita" else "Pagamento"
    linhas = [
        f"Capítulo: {entry.capitulo.nome} nº {entry.capitulo.numero}",
        f"Tipo: {tipo_label}",
        f"Categoria: {entry.categoria}",
        f"Descrição: {entry.descricao}",
        f"Valor: R$ {entry.valor:.2f}",
        f"Vencimento: {entry.data_vencimento.strftime('%d/%m/%Y')}",
        f"Data de {tipo_label.lower()}: {entry.data_pagamento.strftime('%d/%m/%Y %H:%M') if entry.data_pagamento else '-'}",
        f"Lançado por: {entry.criado_por.nome}",
    ]
    for linha in linhas:
        pdf.set_x(pdf.l_margin)
        pdf.multi_cell(pdf.epw, 8, linha)

    pdf_bytes = bytes(pdf.output())
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={"Content-Disposition": f'inline; filename="recibo-{entry.id}.pdf"'},
    )


def _pode_acessar_lancamento(current_user: Usuario, entry: LancamentoFinanceiro) -> bool:
    if current_user.perfil_acesso == "admin":
        return True
    return current_user.capitulo_id == entry.capitulo_id
