--R04A_PESAGENS · Tickets de pesagem
with tb as (
    -- U_TEMPOBALANCA pode ter registro duplicado: fica só o maior (mais recente)
    -- por ESTAB + TICKET + ROMANEIOCONFIG
    select *
    from (
        select
        u.*,
        row_number() over (
            partition by u.estab, u.ticket, u.romaneioconfig
            order by u.datacriacaomov desc, u.rowid desc
        ) as rn
        from u_tempobalanca u
        where cast(u.datacriacaomov as date) between :DTINI and :DTFIM
        and (0 in (:ESTAB) or u.estab in (:ESTAB))
    )
    where rn = 1
)
select distinct
tb.estab as cod_unidade,
tb.estab || '-' || tb.ticket as id_ticket_pesagem,
tb.ticket as num_ticket,
tb.DATAENTRADA as data_hora_entrada,
tb.DATASAIDA as dara_hora_saida,
roma.placa as placa_veiculo,
romacfg.descricao as tipo_operacao,
roma.item as cod_produto,
roma.romaneio as id_romaneio,
roma.pesototal as peso_bruto_kg,
roma.tara,
roma.pesototal - roma.tara as peso_liquido_kg,
case when roma.estornado = 'S' then 'Estornado' else 'Ok' end status_ticket
from tb
inner join roma on
    roma.estab = tb.estab
    and roma.ticket = cast(tb.ticket as varchar2(40))
    and roma.romaneioconfig = tb.romaneioconfig
left join romacfg on romacfg.romaneioconfig = roma.romaneioconfig
