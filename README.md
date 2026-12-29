# Grupo Sem Apego

Sistema para organizar uma banda de pagode: calendário de shows e ensaios, passagem de som, contas individuais e confirmação de presença.

## Estrutura

- `frontend/`: site responsivo baseado no dashboard do Stitch, login, cadastro, gestão de integrantes e eventos.
- `mobile_app/`: app Flutter com login, agenda, detalhes, confirmações e gestão de eventos para produtor/artistas.
- `backend/`: API REST FastAPI, autenticação, regras de acesso e acesso ao PostgreSQL.
- `database/setup.sql`: criação inicial do usuário e banco local.

Site e app usam a mesma API. Contas recém-cadastradas ficam pendentes e só entram depois que um produtor aprovar e atribuir o perfil de artista ou músico. O usuário produtor é criado localmente pelo comando `python -m app.seed_admin`.

## 1. Preparar o PostgreSQL no Windows

Instale o PostgreSQL. Abra o SQL Shell (psql) como superusuário e execute os comandos de `database/setup.sql`, trocando a senha de desenvolvimento. Essa senha também deve aparecer em `backend/.env`.

## 2. Preparar e iniciar a API

No PowerShell, na raiz do projeto:

```powershell
cd backend
py -3.14 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
```

Edite `backend/.env`: atualize a senha do PostgreSQL em `DATABASE_URL` e substitua `JWT_SECRET` por uma chave aleatória longa. Depois, ainda dentro de `backend`, execute:

```powershell
python -m app.seed_admin
uvicorn app.main:app --reload --host 0.0.0.0
```

A API fica em `http://127.0.0.1:8000`; a documentação interativa está em `http://127.0.0.1:8000/docs`.

## 3. Abrir o site

Em outro PowerShell, na raiz do projeto:

```powershell
py -m http.server 5500 --directory frontend
```

Abra `http://127.0.0.1:5500/login.html`. Tailwind CSS e fontes são carregados da internet. O token do site fica apenas na sessão atual do navegador.

## 4. Preparar o Flutter

Instale o Flutter SDK e Android Studio/Android SDK. Como o workspace inicial tinha apenas `pubspec.yaml` e Dart, gere os arquivos de plataforma Android dentro de `mobile_app`:

```powershell
cd mobile_app
flutter create . --platforms android
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

O endereço `10.0.2.2` aponta para o computador anfitrião no emulador Android. Para um telefone físico, use o endereço IP local do computador e ajuste `API_BASE_URL`. Em desenvolvimento local, permita HTTP sem TLS no manifesto Android; use HTTPS ao publicar o sistema.

## Perfis e permissões

- **Produtor:** aprova cadastros, define perfil, gerencia integrantes e eventos e vê todas as presenças.
- **Artista:** cria, edita e exclui qualquer evento e vê todas as presenças.
- **Músico:** consulta agenda/detalhes e altera somente sua confirmação.

Shows exigem data, horário de início e passagem de som. Ensaios usam data e horário de início. O total de integrantes não é limitado a 11.

## Limites do V1

O banco cria as tabelas na inicialização; migrações ainda não foram configuradas. Não há notificações, recuperação de senha, hospedagem ou HTTPS local. Configure uma chave JWT forte e TLS antes de publicar para a banda.
