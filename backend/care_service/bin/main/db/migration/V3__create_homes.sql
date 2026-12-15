-- Nhà của người cao tuổi (1 nhà gắn 1 người già)
CREATE TABLE homes (
    id uuid PRIMARY KEY,
    elderly_id uuid NOT NULL UNIQUE,
    name varchar(255) NOT NULL,
    address varchar(500),
    description text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);
