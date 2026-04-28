----1
create database SalesDB
use SalesDB

create table Customers (
	CustomerID int identity(1, 1) primary key,
	FullName nvarchar(100) not null,
	Email nvarchar(100) unique not null,
	RegistrationDate datetime not null default getdate()
)

create table Orders (
	OrderID int identity(1, 1) primary key,
	CustomerID int not null,
	OrderTotal float not null check (OrderTotal > 0),
	OrderDate datetime not null default getdate(),
	[Status] nvarchar(20) not null default 'Новый',

	foreign key (CustomerID) references Customers (CustomerID)
)

create database LogisticsDB
use LogisticsDB

create table Warehouses (
	WarehouseID int identity(1, 1) primary key,
	[Location] nvarchar(100) unique not null,
	Capacity float not null,
	ManagerContact nvarchar(50) not null default 'Не назначен',
	CreatedDate datetime not null default getdate()
)

create table Shipments (
	ShipmentID int identity(1, 1) primary key,
	WarehouseID int,
	OrderID int,
	TrackingCode nvarchar(50) unique not null,
	[Weight] float not null,
	DispathDate datetime null default getdate(),
	[Status] nvarchar(20) not null default 'Ожидает отправки',

	foreign key (WarehouseID) references Warehouses (WarehouseID)
)

go
create trigger CheckOrderID
on Shipments
after insert, update
as
begin
    if exists (
        select 1 from inserted
        left join [SalesDB].[dbo].[Orders] 
            on inserted.OrderID = [SalesDB].[dbo].[Orders].OrderID
        where [SalesDB].[dbo].[Orders].OrderID is null
    )
    begin
        rollback transaction;
		raiserror ('Ошибка: нет такого OrderID', 1, 1);
    end
end
go


----2
use SalesDB
go

create function fn_GetCustomers()
returns table
as
return (select * from Customers)
go

create function fn_GetOrders()
returns table
as
return (select * from Orders)
go

create function fn_GetOrdersByStatus(@status nvarchar(20))
returns table
as
return (select * from Orders where Orders.[Status] = @status)
go


use LogisticsDB
go

create function fn_GetShipmentsByWarehouse(@wid int)
returns table
as
return (select * from Shipments where Shipments.WarehouseID = @wid)
go

create function fn_GetShipments()
returns table
as
return (select * from Shipments)
go

create function fn_GetWarehouses()
returns table
as
return (select * from Warehouses)
go


----3
use SalesDB
go

create trigger SalesDB_Orders
on Orders
after insert, update
as
begin
	if update([Status])
	begin
		insert into LogisticsDB.dbo.Shipments  
			(WarehouseID, OrderID, TrackingCode, [Weight], DispathDate, [Status])
		select 1, inserted.OrderID, 
		       cast(current_timestamp as nvarchar(20)), 
		       1.0, null, 'Ожидает отправки'
		from inserted
		join deleted on inserted.OrderID = deleted.OrderID
		where inserted.[Status] = 'Подтвержден'
	end
end
go


----4
use SalesDB

insert into Customers (FullName, Email) 
values ('Владик Прокуратура', 'prokuror@email.com')

insert into Customers (FullName, Email) 
values ('Толик Щебень', 'anton@email.com')

insert into Orders (CustomerID, OrderTotal) 
values (1, 5.5)

select * from dbo.fn_GetCustomers()
select * from dbo.fn_GetOrders()

use LogisticsDB

insert into Warehouses ([Location], Capacity) 
values ('г. Волковыск', 500.0)

select * from dbo.fn_GetWarehouses()

use SalesDB

update Orders set [Status] = 'Подтвержден'

use LogisticsDB

select * from dbo.fn_GetShipments()

use SalesDB

insert into Orders (CustomerID, OrderTotal) 
values (1, 0)

select * from dbo.fn_GetOrders()

go
create procedure CustomerProblemUpdate
as
begin
	begin transaction
		begin try
			update Customers 
			set Email = (select top (1) Email from Customers)
			commit transaction
		end try
		begin catch
			rollback transaction
			raiserror('Ошибка транзакции', 0, 0)
		end catch
end

exec CustomerProblemUpdate
select * from dbo.fn_GetCustomers()