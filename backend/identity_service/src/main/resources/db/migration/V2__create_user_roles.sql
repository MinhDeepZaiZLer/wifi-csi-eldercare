create table if not exists user_roles (
    id         uuid primary key,
    user_id    uuid        not null references users (id) on delete cascade,
    role       varchar(30) not null,
    created_at timestamptz not null default now(),
    constraint uq_user_role unique (user_id, role),
    constraint chk_user_role check (role in ('ADMIN', 'CAREGIVER'))
);

create index if not exists idx_user_roles_user on user_roles (user_id);
