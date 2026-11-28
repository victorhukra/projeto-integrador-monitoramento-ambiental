-- ============================================================================
-- PROJETO INTEGRADOR - UTFPR (CÂMPUS LONDRINA)
-- SCRIPT OPCIONAL: IMPORTAÇÃO COMPLETA DAS 59.160 HORAS VIA CSV EXTERNO
--
-- FINALIDADE:
--   Carrega integralmente o arquivo dataset_weather.csv (~12 MB, 2020-2026)
--   no container Docker local (PostgreSQL 15) sem duplicar registros já
--   inseridos pela carga inicial (banco/init/02_dados.sql).
--
-- COMO EXECUTAR (PowerShell, na raiz do repositório):
--   1. Copie o CSV para dentro do container:
--      docker cp caminho\dataset_weather.csv postgres_monitoramento_londrina:/tmp/dataset_weather.csv
--   2. Execute este script SQL no banco:
--      Get-Content -Raw banco/scripts/importar_dataset_completo.sql | docker compose exec -T banco psql -U postgres -d projeto_integrador
-- ============================================================================

-- Etapa 1: Tabela temporária de staging espelhando exatamente as 22 colunas
-- brutas do CSV original (incluindo colunas auxiliares descartadas depois).
CREATE TEMP TABLE tmp_weather_csv (
    time TIMESTAMP,
    image_link VARCHAR(500),
    temperature_2m NUMERIC(5, 2),
    relative_humidity_2m NUMERIC(5, 2),
    dew_point_2m NUMERIC(5, 2),
    apparent_temperature NUMERIC(5, 2),
    weather_code NUMERIC,
    cloud_cover NUMERIC(5, 2),
    pressure_msl NUMERIC(6, 2),
    surface_pressure NUMERIC,
    wind_speed_10m NUMERIC(5, 2),
    wind_direction_10m NUMERIC,
    wind_gusts_10m NUMERIC,
    shortwave_radiation NUMERIC,
    direct_radiation NUMERIC,
    diffuse_radiation NUMERIC,
    direct_normal_irradiance NUMERIC,
    is_day NUMERIC,
    sunshine_duration NUMERIC,
    soil_moisture_0_to_7cm NUMERIC,
    rain NUMERIC,
    precipitation NUMERIC(5, 2)
);

-- Etapa 2: Ingestão em lote de alta velocidade via comando nativo COPY
COPY tmp_weather_csv FROM '/tmp/dataset_weather.csv' WITH (FORMAT csv, HEADER true);

-- Etapa 3: Projeção e saneamento para a tabela definitiva (dataset_weather_goes)
--   - ROUND(weather_code)::INT converte códigos WMO decimais do CSV para inteiro;
--   - COALESCE(precipitation, 0.0) evita valores nulos na coluna de chuva;
--   - ON CONFLICT (time) DO NOTHING ignora horários já carregados no init.
INSERT INTO dataset_weather_goes (
    time, image_link, temperature_2m, relative_humidity_2m, dew_point_2m,
    apparent_temperature, weather_code, cloud_cover, pressure_msl,
    wind_speed_10m, precipitation
)
SELECT
    time, image_link, temperature_2m, relative_humidity_2m, dew_point_2m,
    apparent_temperature, ROUND(weather_code)::INT, cloud_cover, pressure_msl,
    wind_speed_10m, COALESCE(precipitation, 0.0)
FROM tmp_weather_csv
ON CONFLICT (time) DO NOTHING;

-- Etapa 4: Remoção explícita da tabela temporária de staging
DROP TABLE tmp_weather_csv;
