WITH new_bus AS (
    INSERT INTO buses (name, registration_number, total_seats)
    VALUES ('Volvo AC Sleeper', 'DL-01-AB-1234', 10)
    ON CONFLICT (registration_number) DO UPDATE SET name = EXCLUDED.name
    RETURNING id
),
inserted_seats AS (
    INSERT INTO seats (bus_id, seat_number, seat_type)
    SELECT new_bus.id, s.num, s.stype
    FROM new_bus
    CROSS JOIN (VALUES
        ('1A', 'WINDOW'), ('1B', 'AISLE'),
        ('2A', 'WINDOW'), ('2B', 'AISLE'),
        ('3A', 'WINDOW'), ('3B', 'AISLE'),
        ('4A', 'SLEEPER'), ('4B', 'SLEEPER'),
        ('5A', 'SLEEPER'), ('5B', 'SLEEPER')
    ) AS s(num, stype)
    ON CONFLICT (bus_id, seat_number) DO NOTHING
)
INSERT INTO trips (bus_id, origin, destination, departure_time, arrival_time, price_cents)
SELECT
    id,
    'Delhi',
    'Jaipur',
    NOW() + INTERVAL '1 day',
    NOW() + INTERVAL '1 day 5 hours',
    85000 -- Rs 850.00 in paise
FROM new_bus;