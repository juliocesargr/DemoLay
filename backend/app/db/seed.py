"""Popula o banco com dados fictícios para desenvolvimento e testes."""
from datetime import date, datetime, time, timedelta

from app.core.security import hash_password
from app.db.models import (
    Aviso,
    Capitulo,
    Comentario,
    Evento,
    LancamentoFinanceiro,
    Mensalidade,
    PostLike,
    Presenca,
    SocialPost,
    Usuario,
)
from app.db.session import SessionLocal, init_db

SENHA_PADRAO = "demolay123"


def seed() -> None:
    init_db()
    db = SessionLocal()
    try:
        if db.query(Capitulo).first() is not None:
            print("Banco já populado, nada a fazer.")
            return

        capitulo = Capitulo(
            nome="Cavaleiros da Luz",
            numero=123,
            cidade="São Paulo",
            estado="SP",
            historia=(
                "Fundado em 1995, o Capítulo Cavaleiros da Luz tem uma longa "
                "tradição de formar líderes na nossa comunidade, focando "
                "sempre nas sete virtudes cardeais da Ordem DeMolay."
            ),
            contatos="contato@cavaleirosdaluz123.org.br",
        )
        db.add(capitulo)
        db.flush()

        usuarios_data = [
            dict(
                nome="João Silva",
                email="joao.silva@demolay.org",
                nickname="joaosilva",
                cargo="Mestre Conselheiro",
                perfil_acesso="mestre_conselheiro",
                foto_url="https://i.pravatar.cc/150?img=11",
                cid_demolay="DM-000123",
            ),
            dict(
                nome="Pedro Alves",
                email="pedro.alves@demolay.org",
                nickname="pedroalves",
                cargo="Primeiro Conselheiro",
                perfil_acesso="membro",
                foto_url="https://i.pravatar.cc/150?img=12",
                cid_demolay="DM-000124",
            ),
            dict(
                nome="Lucas Mendes",
                email="lucas.mendes@demolay.org",
                nickname="lucasmendes",
                cargo="Membro",
                perfil_acesso="membro",
                foto_url="https://i.pravatar.cc/150?img=13",
                cid_demolay="DM-000125",
            ),
            dict(
                nome="Rafael Costa",
                email="rafael.costa@demolay.org",
                nickname="rafaelcosta",
                cargo="Administrador do Sistema",
                perfil_acesso="admin",
                foto_url="https://i.pravatar.cc/150?img=14",
                cid_demolay="DM-000010",
            ),
            dict(
                nome="Marcos Souza",
                email="visitante@demolay.org",
                nickname="visitante",
                cargo="Visitante",
                perfil_acesso="visitante",
                foto_url="https://i.pravatar.cc/150?img=15",
                cid_demolay=None,
            ),
        ]

        usuarios = []
        for data in usuarios_data:
            usuario = Usuario(
                capitulo_id=capitulo.id,
                nome=data["nome"],
                email=data["email"],
                nickname=data["nickname"],
                senha_hash=hash_password(SENHA_PADRAO),
                cidade="São Paulo",
                estado="SP",
                cargo=data["cargo"],
                foto_url=data["foto_url"],
                perfil_acesso=data["perfil_acesso"],
                cid_demolay=data["cid_demolay"],
                status="Ativo",
            )
            usuarios.append(usuario)
            db.add(usuario)
        db.flush()

        eventos_data = [
            dict(
                titulo="Reunião Ordinária",
                descricao="Reunião ritualística padrão. Traje: Capa.",
                data=date.today() + timedelta(days=2),
                hora=time(20, 0),
                local="Loja Maçônica Luz e Verdade",
                tipo="reuniao_ordinaria",
                limite_participantes=None,
            ),
            dict(
                titulo="Ação Filantrópica - Agasalhos",
                descricao=(
                    "Arrecadação e distribuição de agasalhos para pessoas em "
                    "situação de vulnerabilidade."
                ),
                data=date.today() + timedelta(days=4),
                hora=time(9, 0),
                local="Praça Central",
                tipo="beneficente",
                limite_participantes=30,
            ),
            dict(
                titulo="Congresso Regional",
                descricao=(
                    "Encontro de todos os capítulos da região para "
                    "palestras e confraternização."
                ),
                data=date.today() + timedelta(days=15),
                hora=time(8, 30),
                local="Clube de Campo",
                tipo="congresso",
                limite_participantes=200,
            ),
        ]

        eventos = []
        for data in eventos_data:
            evento = Evento(
                capitulo_id=capitulo.id,
                organizador_id=usuarios[0].id,
                status="aprovado",
                aprovado_por_id=usuarios[0].id,
                aprovado_em=datetime.utcnow(),
                **data,
            )
            eventos.append(evento)
            db.add(evento)
        db.flush()

        for evento in eventos[:1]:
            for usuario in usuarios[:3]:
                db.add(
                    Presenca(
                        evento_id=evento.id,
                        usuario_id=usuario.id,
                        status="Presente",
                    )
                )

        meses = ["05/2026", "06/2026", "07/2026"]
        for usuario in usuarios:
            for i, mes in enumerate(meses):
                status = "Pago" if i < 2 else "Pendente"
                db.add(
                    Mensalidade(
                        usuario_id=usuario.id,
                        mes_referencia=mes,
                        valor=50.0,
                        status=status,
                        data_pagamento=datetime.utcnow() if status == "Pago" else None,
                    )
                )

        avisos_data = [
            dict(
                titulo="Prazo para Taxa de Capitação",
                conteudo=(
                    "O prazo final para o pagamento da taxa de capitação "
                    "anual encerra no final deste mês."
                ),
                autor_id=usuarios[3].id,
            ),
            dict(
                titulo="Nova Diretoria Regional Eleita",
                conteudo="Parabenizamos os novos Mestres Conselheiros Regionais eleitos.",
                autor_id=usuarios[0].id,
            ),
        ]
        for data in avisos_data:
            db.add(Aviso(**data))

        posts_data = [
            dict(
                usuario_id=usuarios[1].id,
                conteudo=(
                    "Excelente Cerimônia de Iniciação hoje! Parabéns aos "
                    f"novos irmãos que ingressaram na Ordem DeMolay, @{usuarios[2].nome}! "
                    "Que as Sete Virtudes guiem seus caminhos."
                ),
                imagem_url="https://images.unsplash.com/photo-1511632765486-a01980e01a18?q=80&w=2070&auto=format&fit=crop",
            ),
            dict(
                usuario_id=usuarios[0].id,
                conteudo=(
                    "Lembrando a todos da nossa Ação Filantrópica de "
                    "arrecadação de agasalhos neste sábado. Contamos com a "
                    "presença de todos do capítulo!"
                ),
            ),
            dict(
                usuario_id=usuarios[2].id,
                conteudo=(
                    "Muito orgulho de pertencer a esta fraternidade. Uma "
                    "vez DeMolay, sempre DeMolay!"
                ),
            ),
        ]
        posts = []
        for data in posts_data:
            post = SocialPost(**data)
            posts.append(post)
            db.add(post)
        db.flush()

        # Curtidas de exemplo
        for usuario in usuarios[:4]:
            db.add(PostLike(post_id=posts[0].id, usuario_id=usuario.id))
        for usuario in usuarios[:2]:
            db.add(PostLike(post_id=posts[2].id, usuario_id=usuario.id))

        # Comentários de exemplo, incluindo uma menção com @
        db.add(
            Comentario(
                post_id=posts[0].id,
                usuario_id=usuarios[3].id,
                conteudo=f"Parabéns a todos, especialmente @{usuarios[1].nome}!",
            )
        )
        db.add(
            Comentario(
                post_id=posts[0].id,
                usuario_id=usuarios[2].id,
                conteudo="Muito feliz por ter participado!",
            )
        )

        # Lançamentos financeiros de exemplo
        lancamentos_data = [
            dict(
                tipo="receita",
                categoria="Mensalidades",
                descricao="Recebimento de mensalidades de julho",
                valor=250.0,
                status="recebido",
                data_vencimento=date.today() - timedelta(days=5),
                data_pagamento=datetime.utcnow() - timedelta(days=4),
                evento_id=None,
            ),
            dict(
                tipo="despesa",
                categoria="Eventos",
                descricao="Compra de agasalhos para ação filantrópica",
                valor=180.0,
                status="pago",
                data_vencimento=date.today() - timedelta(days=1),
                data_pagamento=datetime.utcnow() - timedelta(days=1),
                evento_id=eventos[1].id,
            ),
            dict(
                tipo="despesa",
                categoria="Manutenção",
                descricao="Aluguel do salão para reunião ordinária",
                valor=300.0,
                status="pendente",
                data_vencimento=date.today() + timedelta(days=3),
                data_pagamento=None,
                evento_id=eventos[0].id,
            ),
            dict(
                tipo="receita",
                categoria="Doações",
                descricao="Doação de apoiador do capítulo",
                valor=500.0,
                status="pendente",
                data_vencimento=date.today() + timedelta(days=10),
                data_pagamento=None,
                evento_id=None,
            ),
        ]
        for data in lancamentos_data:
            db.add(
                LancamentoFinanceiro(
                    capitulo_id=capitulo.id,
                    criado_por_id=usuarios[3].id,
                    **data,
                )
            )

        db.commit()
        print(f"Banco populado com sucesso. Senha padrão para todos os usuários: {SENHA_PADRAO}")
        for u in usuarios:
            print(f"  - {u.email} ({u.perfil_acesso})")
    finally:
        db.close()


if __name__ == "__main__":
    seed()
