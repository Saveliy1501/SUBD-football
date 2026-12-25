
create user football identified by football
   default tablespace users
   quota unlimited on users;

grant create session, create table, create sequence, create view,
      create trigger, create procedure to football;
