-- PostgreSQL checks that cannot be expressed by an ordinary row CHECK constraint.
-- Run by backend startup AFTER SQLAlchemy metadata.create_all.
-- A lock on the supertype row serializes concurrent subtype inserts.
-- STATEMENT --
CREATE OR REPLACE FUNCTION validar_subclasse_profissional() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE conselho text;
BEGIN
    SELECT upper(trim(conselho_registro)) INTO conselho
    FROM profissional_saude WHERE cpf = NEW.cpf_profissional FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Profissional % inexistente', NEW.cpf_profissional USING ERRCODE = '23503'; END IF;
    IF TG_TABLE_NAME = 'medico' AND conselho <> 'CRM' THEN
        RAISE EXCEPTION 'MEDICO requer conselho CRM' USING ERRCODE = '23514';
    ELSIF TG_TABLE_NAME = 'farmaceutico' AND conselho <> 'CRF' THEN
        RAISE EXCEPTION 'FARMACEUTICO requer conselho CRF' USING ERRCODE = '23514';
    ELSIF TG_TABLE_NAME = 'enfermeiro' AND conselho <> 'COREN' THEN
        RAISE EXCEPTION 'ENFERMEIRO requer conselho COREN' USING ERRCODE = '23514';
    END IF;
    IF (TG_TABLE_NAME <> 'medico' AND EXISTS(SELECT 1 FROM medico WHERE cpf_profissional=NEW.cpf_profissional))
       OR (TG_TABLE_NAME <> 'farmaceutico' AND EXISTS(SELECT 1 FROM farmaceutico WHERE cpf_profissional=NEW.cpf_profissional))
       OR (TG_TABLE_NAME <> 'enfermeiro' AND EXISTS(SELECT 1 FROM enfermeiro WHERE cpf_profissional=NEW.cpf_profissional)) THEN
       RAISE EXCEPTION 'Profissional não pode pertencer a mais de uma subclasse' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END $$;
-- STATEMENT --
DROP TRIGGER IF EXISTS trg_medico_integridade ON medico;
-- STATEMENT --
CREATE TRIGGER trg_medico_integridade BEFORE INSERT OR UPDATE ON medico
FOR EACH ROW EXECUTE FUNCTION validar_subclasse_profissional();
-- STATEMENT --
DROP TRIGGER IF EXISTS trg_farmaceutico_integridade ON farmaceutico;
-- STATEMENT --
CREATE TRIGGER trg_farmaceutico_integridade BEFORE INSERT OR UPDATE ON farmaceutico
FOR EACH ROW EXECUTE FUNCTION validar_subclasse_profissional();
-- STATEMENT --
DROP TRIGGER IF EXISTS trg_enfermeiro_integridade ON enfermeiro;
-- STATEMENT --
CREATE TRIGGER trg_enfermeiro_integridade BEFORE INSERT OR UPDATE ON enfermeiro
FOR EACH ROW EXECUTE FUNCTION validar_subclasse_profissional();
-- STATEMENT --
CREATE OR REPLACE FUNCTION validar_alteracao_conselho() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
 IF (EXISTS(SELECT 1 FROM medico WHERE cpf_profissional = NEW.cpf) AND upper(trim(NEW.conselho_registro)) <> 'CRM')
 OR (EXISTS(SELECT 1 FROM farmaceutico WHERE cpf_profissional = NEW.cpf) AND upper(trim(NEW.conselho_registro)) <> 'CRF')
 OR (EXISTS(SELECT 1 FROM enfermeiro WHERE cpf_profissional = NEW.cpf) AND upper(trim(NEW.conselho_registro)) <> 'COREN') THEN
    RAISE EXCEPTION 'Conselho profissional incompatível com subclasse cadastrada' USING ERRCODE = '23514';
 END IF;
 RETURN NEW;
END $$;
-- STATEMENT --
DROP TRIGGER IF EXISTS trg_alteracao_conselho ON profissional_saude;
-- STATEMENT --
CREATE TRIGGER trg_alteracao_conselho BEFORE UPDATE OF conselho_registro ON profissional_saude
FOR EACH ROW EXECUTE FUNCTION validar_alteracao_conselho();
-- STATEMENT --
CREATE OR REPLACE FUNCTION validar_paciente_consulta_atendimento() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.id_consulta IS NOT NULL AND NOT EXISTS (
  SELECT 1 FROM consulta WHERE id_consulta=NEW.id_consulta AND cpf_paciente=NEW.cpf_paciente
 ) THEN RAISE EXCEPTION 'Consulta e atendimento devem pertencer ao mesmo paciente' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
-- STATEMENT --
DROP TRIGGER IF EXISTS trg_consulta_atendimento ON atendimento;
-- STATEMENT --
CREATE TRIGGER trg_consulta_atendimento BEFORE INSERT OR UPDATE ON atendimento
FOR EACH ROW EXECUTE FUNCTION validar_paciente_consulta_atendimento();
-- STATEMENT --
CREATE OR REPLACE FUNCTION validar_alteracao_paciente_consulta() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
 IF EXISTS (SELECT 1 FROM atendimento WHERE id_consulta = NEW.id_consulta AND cpf_paciente <> NEW.cpf_paciente) THEN
  RAISE EXCEPTION 'Consulta referenciada por atendimento de outro paciente' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
-- STATEMENT --
DROP TRIGGER IF EXISTS trg_alteracao_paciente_consulta ON consulta;
-- STATEMENT --
CREATE TRIGGER trg_alteracao_paciente_consulta BEFORE UPDATE OF cpf_paciente ON consulta
FOR EACH ROW EXECUTE FUNCTION validar_alteracao_paciente_consulta();
