-- =============================================================================
-- BANCO: producao
-- 03_dados.sql - Carga de dados fictícios (reprodutível, semente fixa)
-- Período dos pedidos: jan/2024 a nov/2026, com sazonalidade de safra
-- (pico de vendas entre julho e novembro, antes do plantio da soja).
-- =============================================================================

INSERT INTO regiao (id_regiao, nome) VALUES
    (1, 'Norte'), (2, 'Nordeste'), (3, 'Centro-Oeste'), (4, 'Sudeste'), (5, 'Sul');

INSERT INTO estado (uf, nome, id_regiao) VALUES
    ('BA', 'Bahia', 2),            ('PI', 'Piauí', 2),           ('MA', 'Maranhão', 2),
    ('TO', 'Tocantins', 1),        ('PA', 'Pará', 1),
    ('MT', 'Mato Grosso', 3),      ('GO', 'Goiás', 3),           ('MS', 'Mato Grosso do Sul', 3),
    ('MG', 'Minas Gerais', 4),     ('SP', 'São Paulo', 4),
    ('PR', 'Paraná', 5),           ('RS', 'Rio Grande do Sul', 5);

INSERT INTO categoria_produto (id_categoria, nome) VALUES
    (1, 'Formulado NPK'), (2, 'Nitrogenado'), (3, 'Fosfatado'),
    (4, 'Potássico'),     (5, 'Especialidade');

INSERT INTO produto (codigo_sku, descricao, formulacao, id_categoria, embalagem, preco_lista_t) VALUES
    ('NPK-041408-BB', 'Formulado 04-14-08 Plantio',         '04-14-08', 1, 'BIG BAG 1T', 2950.00),
    ('NPK-021820-BB', 'Formulado 02-18-20 Soja',            '02-18-20', 1, 'BIG BAG 1T', 3180.00),
    ('NPK-081620-BB', 'Formulado 08-16-20 Milho',           '08-16-20', 1, 'BIG BAG 1T', 3240.00),
    ('NPK-200020-SC', 'Formulado 20-00-20 Cobertura',       '20-00-20', 1, 'SACO 50KG',  3420.00),
    ('NPK-100510-SC', 'Formulado 10-05-10 Café',            '10-05-10', 1, 'SACO 50KG',  3050.00),
    ('URE-450000-GR', 'Ureia Granulada 45% N',              '45-00-00', 2, 'GRANEL',     2780.00),
    ('URE-450000-BB', 'Ureia Granulada 45% N',              '45-00-00', 2, 'BIG BAG 1T', 2890.00),
    ('SAM-210000-BB', 'Sulfato de Amônio',                  '21-00-00', 2, 'BIG BAG 1T', 1980.00),
    ('MAP-115200-GR', 'MAP Fosfato Monoamônico',            '11-52-00', 3, 'GRANEL',     4150.00),
    ('MAP-115200-BB', 'MAP Fosfato Monoamônico',            '11-52-00', 3, 'BIG BAG 1T', 4290.00),
    ('SSP-001800-BB', 'Superfosfato Simples',               '00-18-00', 3, 'BIG BAG 1T', 1850.00),
    ('KCL-000060-GR', 'Cloreto de Potássio',                '00-00-60', 4, 'GRANEL',     2650.00),
    ('KCL-000060-BB', 'Cloreto de Potássio',                '00-00-60', 4, 'BIG BAG 1T', 2760.00),
    ('ESP-100030-SC', 'Organomineral Premium',              '10-00-30', 5, 'SACO 50KG',  4680.00),
    ('ESP-000000-SC', 'Micronutrientes Zn+B (FTE)',         '00-00-00', 5, 'SACO 50KG',  6200.00);

INSERT INTO unidade_fabril (nome, cidade, uf) VALUES
    ('Misturadora Candeias',     'Candeias',              'BA'),
    ('Misturadora Rondonópolis', 'Rondonópolis',          'MT'),
    ('Misturadora Uberaba',      'Uberaba',               'MG'),
    ('Misturadora Paranaguá',    'Paranaguá',             'PR');

INSERT INTO vendedor (nome, email, uf_atuacao) VALUES
    ('Carlos Menezes',   'carlos.menezes@agrofert.com.br',  'BA'),
    ('Fernanda Lima',    'fernanda.lima@agrofert.com.br',   'MT'),
    ('Ricardo Alves',    'ricardo.alves@agrofert.com.br',   'GO'),
    ('Juliana Costa',    'juliana.costa@agrofert.com.br',   'MG'),
    ('Marcos Ribeiro',   'marcos.ribeiro@agrofert.com.br',  'PR'),
    ('Patrícia Souza',   'patricia.souza@agrofert.com.br',  'MS'),
    ('André Nogueira',   'andre.nogueira@agrofert.com.br',  'PI');

INSERT INTO cliente (razao_social, documento, tipo_cliente, cidade, uf) VALUES
    ('Agro Oeste Insumos Ltda',             '11.111.111/0001-01', 'REVENDA',        'Luís Eduardo Magalhães', 'BA'),
    ('Cooperativa Agrícola do Oeste Baiano', '11.111.111/0001-02', 'COOPERATIVA',    'Barreiras',              'BA'),
    ('Fazenda Santa Clara',                 '123.456.789-01',     'PRODUTOR RURAL', 'São Desidério',          'BA'),
    ('Cerrado Agronegócios Ltda',           '11.111.111/0001-04', 'REVENDA',        'Uruçuí',                 'PI'),
    ('Fazenda Boa Esperança',               '123.456.789-02',     'PRODUTOR RURAL', 'Balsas',                 'MA'),
    ('Tocantins Agro Comércio',             '11.111.111/0001-06', 'REVENDA',        'Porto Nacional',         'TO'),
    ('Grãos do Pará Ltda',                  '11.111.111/0001-07', 'REVENDA',        'Paragominas',            'PA'),
    ('Coopermat Cooperativa Mista',         '11.111.111/0001-08', 'COOPERATIVA',    'Sorriso',                'MT'),
    ('Fazenda Três Irmãos',                 '123.456.789-03',     'PRODUTOR RURAL', 'Lucas do Rio Verde',     'MT'),
    ('Mato Grosso Insumos S.A.',            '11.111.111/0001-10', 'REVENDA',        'Rondonópolis',           'MT'),
    ('Fazenda Rio Verde',                   '123.456.789-04',     'PRODUTOR RURAL', 'Sapezal',                'MT'),
    ('Goiás Agrícola Ltda',                 '11.111.111/0001-12', 'REVENDA',        'Rio Verde',              'GO'),
    ('Comigo Cooperativa (fict.)',          '11.111.111/0001-13', 'COOPERATIVA',    'Jataí',                  'GO'),
    ('Fazenda Ponte Alta',                  '123.456.789-05',     'PRODUTOR RURAL', 'Cristalina',             'GO'),
    ('Pantanal Agro Ltda',                  '11.111.111/0001-15', 'REVENDA',        'Dourados',               'MS'),
    ('Fazenda Santa Rita',                  '123.456.789-06',     'PRODUTOR RURAL', 'Maracaju',               'MS'),
    ('Café do Cerrado Coop.',               '11.111.111/0001-17', 'COOPERATIVA',    'Patrocínio',             'MG'),
    ('Triângulo Insumos Ltda',              '11.111.111/0001-18', 'REVENDA',        'Uberlândia',             'MG'),
    ('Fazenda Monte Alegre',                '123.456.789-07',     'PRODUTOR RURAL', 'Unaí',                   'MG'),
    ('Paulista Fertilizantes Com.',         '11.111.111/0001-20', 'REVENDA',        'Ribeirão Preto',         'SP'),
    ('Usina Bela Vista (fict.)',            '11.111.111/0001-21', 'PRODUTOR RURAL', 'Sertãozinho',            'SP'),
    ('Coopar Cooperativa Paranaense',       '11.111.111/0001-22', 'COOPERATIVA',    'Cascavel',               'PR'),
    ('Campos Gerais Agro Ltda',             '11.111.111/0001-23', 'REVENDA',        'Ponta Grossa',           'PR'),
    ('Fazenda Sossego',                     '123.456.789-08',     'PRODUTOR RURAL', 'Guarapuava',             'PR'),
    ('Gaúcha Insumos Agrícolas',            '11.111.111/0001-25', 'REVENDA',        'Cruz Alta',              'RS'),
    ('Cotrijal Cooperativa (fict.)',        '11.111.111/0001-26', 'COOPERATIVA',    'Não-Me-Toque',           'RS');


-- Geração dos pedidos -----------------------------------------------------------
-- A semente fixa garante que todo mundo que rodar o script obtém os mesmos dados.
SELECT setseed(0.42);

DO $$
DECLARE
    v_data          DATE;
    v_peso          NUMERIC;
    v_qtd_pedidos   INT;
    v_id_pedido     INT;
    v_cliente       RECORD;
    v_vendedor      INT;
    v_unidade       SMALLINT;
    v_status        VARCHAR(10);
    v_seq           INT := 0;
    v_itens         INT;
    v_produto       INT;
    i               INT;
    j               INT;
BEGIN
    FOR v_data IN
        SELECT d::date FROM generate_series('2024-01-02'::date, '2026-11-30'::date, interval '1 day') d
    LOOP
        -- Sazonalidade: jul-nov vende muito mais (pré-plantio da safra de verão)
        v_peso := CASE
                      WHEN EXTRACT(MONTH FROM v_data) BETWEEN 7 AND 11 THEN 2.0
                      WHEN EXTRACT(MONTH FROM v_data) IN (1, 2, 3)      THEN 1.0  -- safrinha
                      ELSE 0.6
                  END;
        IF EXTRACT(ISODOW FROM v_data) IN (6, 7) THEN
            v_peso := v_peso * 0.15;   -- pouco movimento no fim de semana
        END IF;

        v_qtd_pedidos := floor(random() * v_peso * 2.5 + 0.25)::int;

        FOR i IN 1 .. v_qtd_pedidos LOOP
            v_seq := v_seq + 1;

            SELECT c.id_cliente, c.uf INTO v_cliente
              FROM cliente c ORDER BY random() LIMIT 1;

            -- vendedor do mesmo estado, se houver; senão um qualquer; 10% venda direta
            IF random() < 0.10 THEN
                v_vendedor := NULL;
            ELSE
                SELECT id_vendedor INTO v_vendedor
                  FROM vendedor
                 ORDER BY (uf_atuacao = v_cliente.uf) DESC, random()
                 LIMIT 1;
            END IF;

            -- unidade mais próxima (regra simples por região)
            v_unidade := CASE
                             WHEN v_cliente.uf IN ('BA', 'PI', 'MA', 'TO', 'PA') THEN 1
                             WHEN v_cliente.uf IN ('MT', 'GO', 'MS')             THEN 2
                             WHEN v_cliente.uf IN ('MG', 'SP')                   THEN 3
                             ELSE 4
                         END;

            -- pedidos recentes ainda podem estar em aberto; ~4% cancelados
            v_status := CASE
                            WHEN v_data > DATE '2026-11-20' AND random() < 0.6 THEN 'ABERTO'
                            WHEN random() < 0.04                               THEN 'CANCELADO'
                            ELSE 'FATURADO'
                        END;

            INSERT INTO pedido (numero_pedido, id_cliente, id_vendedor, id_unidade,
                                data_pedido, data_faturamento, status, valor_frete)
            VALUES ('PV' || lpad(v_seq::text, 6, '0'),
                    v_cliente.id_cliente, v_vendedor, v_unidade,
                    v_data,
                    CASE WHEN v_status = 'FATURADO'
                         THEN LEAST(v_data + (1 + floor(random() * 6))::int, DATE '2026-11-30') END,
                    v_status,
                    round((800 + random() * 7200)::numeric, 2))
            RETURNING id_pedido INTO v_id_pedido;

            v_itens := 1 + floor(random() * 3)::int;
            FOR j IN 1 .. v_itens LOOP
                SELECT id_produto INTO v_produto
                  FROM produto
                 WHERE id_produto NOT IN (SELECT id_produto FROM item_pedido WHERE id_pedido = v_id_pedido)
                 ORDER BY random() LIMIT 1;

                INSERT INTO item_pedido (id_pedido, id_produto, quantidade_t, percentual_desconto)
                VALUES (v_id_pedido, v_produto,
                        round((5 + random() * 95)::numeric, 3),
                        (ARRAY[0, 0, 0, 2, 3, 5, 7.5])[1 + floor(random() * 7)::int]);
                -- preco_unitario_t fica nulo de propósito: o trigger preenche
            END LOOP;
        END LOOP;
    END LOOP;
END;
$$;

-- Ajuste final: os carimbos de criação/atualização passam a refletir a data do
-- pedido (dados históricos). Os triggers de usuário são desligados só neste
-- ajuste, senão o trg_*_atualizado sobrescreveria atualizado_em com now().
ALTER TABLE pedido      DISABLE TRIGGER USER;
ALTER TABLE item_pedido DISABLE TRIGGER USER;
UPDATE pedido
   SET criado_em = data_pedido, atualizado_em = data_pedido;
UPDATE item_pedido i
   SET criado_em = p.data_pedido, atualizado_em = p.data_pedido
  FROM pedido p
 WHERE p.id_pedido = i.id_pedido;
ALTER TABLE pedido      ENABLE TRIGGER USER;
ALTER TABLE item_pedido ENABLE TRIGGER USER;

ANALYZE;
