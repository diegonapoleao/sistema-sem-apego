from getpass import getpass

from sqlalchemy import select

from app.database import SessionLocal
from app.models import User
from app.security import hash_password


def main():
    username = input("Usuário do produtor: ").strip()
    password = getpass("Senha (mínimo 10 caracteres): ")
    if len(password) < 10:
        raise SystemExit("A senha precisa ter pelo menos 10 caracteres.")
    with SessionLocal() as db:
        if db.scalar(select(User).where(User.username == username)):
            raise SystemExit("Esse usuário já existe.")
        db.add(User(username=username, password_hash=hash_password(password), full_name="Produtor", phone="", status="approved", role="producer"))
        db.commit()
    print("Conta de produtor criada.")


if __name__ == "__main__":
    main()
