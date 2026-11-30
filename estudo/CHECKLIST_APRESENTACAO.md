# Checklist de apresentação — Grupo 3

## Antes do dia

- [ ] Baixei/extrai o ZIP em `~/BD/Projeto Final/Grupo3_Farmacoterapia_Completo`.
- [ ] Guardei o `.env` somente na minha máquina e a senha não aparece em prints.
- [ ] Rodei `bash scripts/SUPER_MEGA_FEDORA.sh preparar` com internet.
- [ ] Verifiquei os arquivos XML do diagrams.net, lembrando que são **reconstruções**.
- [ ] Ensaiei a leitura das oito consultas Q1–Q8.
- [ ] Distribuí as perguntas do guia entre integrantes.

## No dia

- [ ] Executei `bash scripts/SUPER_MEGA_FEDORA.sh apresentar`.
- [ ] `docker compose ps -a` mostra três serviços ativos/saudáveis conforme healthchecks.
- [ ] `curl -i http://127.0.0.1:8080/health` responde 200 e PostgreSQL.
- [ ] Interface `http://127.0.0.1:8080` funciona.
- [ ] Swagger `http://127.0.0.1:8080/docs` abre.
- [ ] Seed fictício, testes PostgreSQL e consultas SQL executaram sem erro.
- [ ] Tenho um terminal `psql` aberto em `\dt` ou `\d medicao_clinica`.
- [ ] Abri relatório, slides e diagramas, com zoom legível.
- [ ] Salvei evidências da execução, sem `.env`.

## Depois

- [ ] `docker compose down` para os serviços sem apagar o volume.
- [ ] Arquivo final de entrega não contém `.env`, `.venv`, caches ou evidências com senhas.
- [ ] Não declarei como executado nenhum teste que não rodei no Fedora.
