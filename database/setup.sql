-- Execute como superusuário do PostgreSQL uma única vez.
-- Troque a senha e use o mesmo valor em backend/.env.
CREATE ROLE banda LOGIN PASSWORD 'troque-esta-senha-local';
CREATE DATABASE ritmo_da_banda OWNER banda;
