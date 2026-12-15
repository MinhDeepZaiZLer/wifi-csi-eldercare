create table if not exists users (
    id            uuid primary key,
    email         varchar(150) not null unique,
    password_hash varchar(255) not null,
    full_name     varchar(255) not null,
    phone         varchar(30),
    status        varchar(20)  not null default 'ACTIVE',
    created_at    timestamptz  not null default now(),
    updated_at    timestamptz  not null default now(),
    constraint chk_users_status check (status in ('ACTIVE', 'INACTIVE', 'LOCKED'))
);
