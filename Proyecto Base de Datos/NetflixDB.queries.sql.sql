-- 1. consultas multitabla, agrupadas y/o subconsultas
-- consulta 1

-- mostrar el título de cada publicación, su tipo, el nombre de los actores que participan y 
-- el papel que interpreta cada uno.

select p.titulo , p.tipo , a.nombre , ai.papel 
from publicacion p inner join actor_interpreta ai 
	on p.id_publicacion = ai.PUBLICACION_id_publicacion inner join actor a 
	on ai.ACTOR_idACTOR = a.idACTOR;


-- consulta 2

-- mostrar cuántos actores tiene cada publicación, agrupando por publicación y 
-- ordenando de mayor a menor número de actores.

select p.titulo ,count(*) as ActoresPorPublicacion
from publicacion p inner join actor_interpreta ai 
	on p.id_publicacion = ai.PUBLICACION_id_publicacion inner join actor a 
	on ai.ACTOR_idACTOR = a.idACTOR
group by 1
order by 2 desc;


-- consulta 3

-- mostrar la nota media de cada publicación junto con el número total de valoraciones recibidas.


select p.id_publicacion,
	p.titulo,
	AVG(v.valoracion) as ValoracionMediaPublicacion,
	count(*) as NumeroDeVecesValorada
from publicacion p inner join valoracion v 
	on p.id_publicacion = v.PUBLICACION_id_publicacion
group by p.titulo, p.id_publicacion;

-- consulta 4

-- mostrar los perfiles que más minutos han visto en la plataforma, indicando el nombre del perfil, 
-- el usuario al que pertenece y el total de minutos vistos.

select p.nombre,
	u.idUSUARIO,
	SUM(hv.minutos_vistos) as TotalMinutosVistos,
	count(p2.id_publicacion) as ContenidoVisto
from perfil p inner join historial_visualizacion hv 
	on p.idPERFIL = hv.PERFIL_idPERFIL inner join usuario u 
	on p.USUARIO_idUSUARIO = u.idUSUARIO inner join publicacion p2 
	on hv.PUBLICACION_id_publicacion = p2.id_publicacion
group by p.nombre , u.idUSUARIO
order by totalminutosvistos desc
limit 10;



-- consulta 5

-- mostrar las publicaciones que tienen una valoración media superior a la media general de todas las publicaciones.


select p.id_publicacion ,p.titulo ,avg(v.valoracion) as ValoracionMedia
from publicacion p inner join valoracion v 
	on p.id_publicacion = v.PUBLICACION_id_publicacion
group by id_publicacion ,p.titulo 
having avg(v.valoracion) >(
	select avg(v2.valoracion)
	from valoracion v2
);

-- 2. vistas
-- vista 1

-- crear una vista que muestre cada publicación junto con sus actores y el papel que interpreta cada uno.

create view resumen_publicacion_actor as
select p.id_publicacion , p.titulo , p.tipo , a.nombre, ai.papel 
from publicacion p inner join actor_interpreta ai 
	on p.id_publicacion = ai.PUBLICACION_id_publicacion inner join actor a 
	on ai.ACTOR_idACTOR = a.idACTOR;

select *
from resumen_publicacion_actor;


-- vista 2

-- crear una vista que muestre el historial de visualización de los perfiles, incluyendo el nombre del perfil, 
-- el usuario, la publicación vista, los minutos vistos y si fue completada.

create view resumen_historial_visualizacion2 as
select 
	p2.nombre as NombrePerfil,
	p2.tipo_perfil,
	p2.USUARIO_idUSUARIO,
	p.id_publicacion,
	p.titulo,
	p.tipo,
	p.duracion,
	hv.minutos_vistos,
	case 
		when p.duracion = hv.minutos_vistos then 'Si'
		when p.tipo = 'PELICULA' and p.duracion > hv.minutos_vistos then 'No'
		when p.tipo = 'SERIE' and p.duracion > hv.minutos_vistos then 'En progreso de terminar la serie'
	end as publicacionCompletada	
from publicacion p inner join historial_visualizacion hv 
	on p.id_publicacion = hv.PUBLICACION_id_publicacion inner join perfil p2
	on p2.idPERFIL = hv.PERFIL_idPERFIL;

select *
from resumen_historial_visualizacion2;


-- 3. funciones

-- función 1

-- crear una función que reciba el identificador de una publicación y devuelva 
-- el número total de veces que ha sido visualizada.

DELIMITER //
create function cuantas_visualizacion_publicacion (p_id_publicacion varchar(45))
returns int
deterministic
begin
	declare totalVecesVisualizada int default 0;


	select count(*) into totalVecesVisualizada
	from historial_visualizacion hv 
	where hv.PUBLICACION_id_publicacion = p_id_publicacion;
	
	return totalVecesVisualizada;
	
end //
DELIMITER ;

select cuantas_visualizacion_publicacion('PUB0003');

alter table historial_visualizacion add VecesVisualizada int default 0;
update historial_visualizacion hv set VecesVisualizada = cuantas_visualizacion_publicacion(hv.PUBLICACION_id_publicacion);

alter table historial_visualizacion drop column completado;


-- crear una función que reciba el identificador de un usuario y devuelva el total de minutos vistos entre todos sus perfiles.

DELIMITER //

create function calcular_minutos_usuario(p_id_usuario int)
returns int
deterministic
begin
    declare total_minutos int default 0;

    select ifnull(sum(h.minutos_vistos), 0) into total_minutos
    from usuario u inner join perfil p 
    on u.idUSUARIO = p.USUARIO_idUSUARIO inner join historial_visualizacion h
    on p.idPERFIL = h.PERFIL_idPERFIL
    where u.idUSUARIO = p_id_usuario;

    return total_minutos;
    
end //

DELIMITER ;

select calcular_minutos_usuario(1);


-- Procedimientos

-- crear un procedimiento que muestre un resumen de un usuario, 
-- indicando sus perfiles, el total de minutos vistos y el número de visualizaciones realizadas.



DELIMITER //

create procedure resumen_usuario(p_id_usuario int)
begin
    select 
        u.idUSUARIO,
        u.nombre as usuario,
        p.nombre as perfil,
        count(h.id_historial) as total_visualizaciones,
        ifnull(sum(h.minutos_vistos), 0) as minutos_totales
    from usuario u inner join perfil p
    	on u.idUSUARIO = p.USUARIO_idUSUARIO left join historial_visualizacion h
    	on p.idPERFIL = h.PERFIL_idPERFIL
    where u.idUSUARIO = p_id_usuario
    group by u.idUSUARIO, u.nombre, p.nombre;
end //

DELIMITER ;


call resumen_usuario(1);

-- crear un procedimiento que reciba una publicación y muestre una categoría 
-- según su valoración media: excelente, buena, normal o baja.

DELIMITER //

create procedure clasificar_publicacion_por_valoracion(in p_id_publicacion varchar(45))
begin
	
    declare media decimal(4,2);

    select round(avg(valoracion), 2) into media
    from valoracion
    where PUBLICACION_id_publicacion = p_id_publicacion;

    select 
        p.id_publicacion,
        p.titulo,
        media as valoracion_media,
        case 
            when media >= 8 then 'Excelente'
            when media >= 6 then 'Buena'
            when media >= 4 then 'Normal'
            else 'Baja'
        end as categoria
    from publicacion p
    where p.id_publicacion = p_id_publicacion;
end //

DELIMITER ;



call clasificar_publicacion_por_valoracion('PUB0001');


-- Crear un procedimiento que reciba un número máximo de visualizaciones y muestre las publicaciones que han sido vistas 
-- menos veces que ese valor, usando la función cuantas_visualizacion_publicacion.

DELIMITER //

create procedure publicaciones_con_pocas_visualizaciones(p_max_visualizaciones int)
begin
    select 
        p.id_publicacion,
        p.titulo,
        p.tipo,
        cuantas_visualizacion_publicacion(p.id_publicacion) as total_visualizaciones
    from publicacion p
    where cuantas_visualizacion_publicacion(p.id_publicacion) < p_max_visualizaciones
    order by total_visualizaciones asc;
end //

DELIMITER ;

call publicaciones_con_pocas_visualizaciones(5);

-- trigger 1:

-- crear un trigger que, cuando se actualice plan de suscripcion de un usuario, 
-- guarde sus datos de suscripción en la tabla CANCELACION_SUSCRIPCION.

create table CANCELACION_SUSCRIPCION (
    id_cancelacion int auto_increment primary key,
    id_usuario int,
    nombre_usuario varchar(45),
    email varchar(45),
    id_suscripcion int,
    fecha_cancelacion datetime
);


alter table USUARIO
add estado_suscripcion enum('ACTIVA','CANCELADA') not null default 'ACTIVA';

DELIMITER //

create trigger after_update_cancelacion_suscripcion
after update on USUARIO
for each row
begin
    if old.estado_suscripcion = 'ACTIVA' 
       and new.estado_suscripcion = 'CANCELADA' then

        insert into CANCELACION_SUSCRIPCION
        (id_usuario, nombre_usuario, email, id_suscripcion, fecha_cancelacion)
        values
        (old.idUSUARIO,old.nombre,old.email,old.PLAN_SUSCRIPCION_id_suscripcion,now());

    end if;
end //

DELIMITER ;

update USUARIO
set estado_suscripcion = 'ACTIVA';

update USUARIO
set estado_suscripcion = 'CANCELADA'
where idUSUARIO = 1;

select *
from CANCELACION_SUSCRIPCION;

-- trigger 2:

DELIMITER //

create trigger before_insert_valoracion_rango
before insert on VALORACION
for each row
begin
    if new.valoracion < 1 or new.valoracion > 10 then
        signal sqlstate '45100'
        set message_text = 'La valoración debe estar entre 1 y 10';
    end if;
end //

DELIMITER ;


insert into VALORACION
(PUBLICACION_id_publicacion, USUARIO_idUSUARIO, valoracion, comentario, fecha_valoracion)
values
('PUB0001', 1, 15, 'valoracion incorrecta', curdate());

insert into VALORACION
(PUBLICACION_id_publicacion, USUARIO_idUSUARIO, valoracion, comentario, fecha_valoracion)
values
('PUB0002', 1, 8, 'buena publicacion', curdate());
