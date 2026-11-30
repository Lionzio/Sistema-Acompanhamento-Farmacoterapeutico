# Execução e demonstração — Fedora

## 1. Terminal — entrar no projeto

```bash
cd "/home/thiago_jj/BD/Projeto Final/Grupo3_Farmacoterapia_Completo"
```

## 2. Antes do dia — apenas preparar

```bash
bash scripts/SUPER_MEGA_FEDORA.sh preparar
```

O comando cria `.env` local se necessário, verifica arquivos e testes e pré-constrói/pré-baixa imagens. Requer internet para imagens/pacotes na primeira execução, mas não inicia contêineres.

## 3. No dia — iniciar e validar

```bash
bash scripts/SUPER_MEGA_FEDORA.sh apresentar
```

Este modo sobe os serviços e executa seed fictício (somente se não houver pacientes), verificação PostgreSQL, oito consultas SQL e grava evidências.

## 4. Consulta SQL ao vivo

```bash
bash scripts/CONSULTAS_TERMINAL_FEDORA.sh
```

O script faz apenas leituras do banco (além de criar um arquivo de saída local). Para `psql` interativo:

```bash
docker compose exec db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

Dentro do `psql`:

```sql
\dt
\d paciente
\d medicao_clinica
SELECT cpf, nome_completo FROM paciente;
\q
```

## 5. Diagnóstico

```bash
bash scripts/SUPER_MEGA_FEDORA.sh diagnosticar
docker compose logs --no-color --tail=150 backend
```

`/health` é JSON, não página web. A porta é `APP_PORT` do `.env` (8080 por padrão). Testes Python/SQLite não substituem `app.check_postgres`.

## 6. Encerrar preservando dados

```bash
docker compose down
```

Não utilizar `down -v` em operação normal. Nunca enviar `.env`, `.venv` e outros segredos.
