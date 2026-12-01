select
tpcc.property_id as id_propriedade,
tpp.name as nome_fazenda,
tpcc.year,
tpcc.crop,
tpcc.quotation,
tpcc.cost_per_hectare,
tpcc.productivity,
tpcc.total_productive_area
from os_jobs.tarken_properties_consolidated_crop tpcc
inner join os_jobs.tarken_properties_property tpp on tpp.id = tpcc.property_id