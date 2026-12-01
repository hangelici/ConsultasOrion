select
tpp.id  as id_propriedade,
tpp.name as nome_propriedade,
tpp.city as cidade,
tpp.state as estado,
tpp.ownership_type,
tccc.name as proprietario,
tppo.percent as porcentagem,
tpp.total_area,
tpp.productive_area
from os_jobs.tarken_properties_property tpp
left join os_jobs.tarken_properties_property_owner tppo on tppo.property_id = tpp.id
left join os_jobs.tarken_customers_client_contact tccc on tccc.id = tppo.owner_id 