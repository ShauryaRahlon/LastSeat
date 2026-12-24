CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. Users
CREATE TABLE IF NOT EXISTS users (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name          TEXT NOT NULL,
    email         TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Buses
CREATE TABLE IF NOT EXISTS buses (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name                TEXT NOT NULL,
    registration_number TEXT NOT NULL UNIQUE,
    total_seats         INT NOT NULL CHECK (total_seats > 0),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Seats (physical seats on a bus — NO availability flag here)
CREATE TABLE IF NOT EXISTS seats (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    bus_id      UUID NOT NULL REFERENCES buses(id) ON DELETE CASCADE,
    seat_number TEXT NOT NULL,
    seat_type   TEXT NOT NULL CHECK (seat_type IN ('WINDOW', 'AISLE', 'SLEEPER')),
    UNIQUE (bus_id, seat_number)
);

-- 4. Trips (a specific scheduled journey for a bus)
CREATE TABLE IF NOT EXISTS trips (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    bus_id         UUID NOT NULL REFERENCES buses(id),
    origin         TEXT NOT NULL,
    destination    TEXT NOT NULL,
    departure_time TIMESTAMPTZ NOT NULL,
    arrival_time   TIMESTAMPTZ NOT NULL,
    price_cents    INT NOT NULL CHECK (price_cents > 0),
    status         TEXT NOT NULL DEFAULT 'SCHEDULED' CHECK (status IN ('SCHEDULED', 'CANCELLED', 'COMPLETED')),
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (arrival_time > departure_time)
);

-- Index for fast trip search by cities and departure time
CREATE INDEX IF NOT EXISTS idx_trips_search
    ON trips (origin, destination, departure_time);

-- 5. Bookings (header record for a user's booking)
CREATE TABLE IF NOT EXISTS bookings (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           UUID NOT NULL REFERENCES users(id),
    trip_id           UUID NOT NULL REFERENCES trips(id),
    status            TEXT NOT NULL CHECK (status IN ('CONFIRMED', 'CANCELLED', 'REFUNDED')),
    total_price_cents INT NOT NULL CHECK (total_price_cents >= 0),
    idempotency_key   TEXT NOT NULL UNIQUE,
    payment_reference TEXT,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_bookings_user_id ON bookings (user_id, created_at DESC);

-- 6. Booking Seats (join table: supports multi-seat bookings)
CREATE TABLE IF NOT EXISTS booking_seats (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id UUID NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
    trip_id    UUID NOT NULL REFERENCES trips(id),
    seat_id    UUID NOT NULL REFERENCES seats(id),
    status     TEXT NOT NULL CHECK (status IN ('CONFIRMED', 'CANCELLED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- THE CORE CORRECTNESS GUARDRAIL:
-- Only one CONFIRMED row can ever exist for a given (trip_id, seat_id).
-- Cancelled rows are ignored by this index, so cancelled seats become bookable again.
CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_active_trip_seat
    ON booking_seats (trip_id, seat_id)
    WHERE status = 'CONFIRMED';