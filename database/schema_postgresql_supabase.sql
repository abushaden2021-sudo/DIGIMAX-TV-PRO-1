-- =========================================================
-- DIGIMAX TV PRO - PostgreSQL / Supabase Database Schema
-- =========================================================

CREATE TABLE IF NOT EXISTS app_settings (
    id SERIAL PRIMARY KEY,
    app_name VARCHAR(100) DEFAULT 'DIGIMAX TV PRO',
    allow_user_pass BOOLEAN DEFAULT TRUE,
    allow_active_code BOOLEAN DEFAULT TRUE,
    auto_failover_enabled BOOLEAN DEFAULT TRUE,
    failover_interval_sec INT DEFAULT 120,
    auto_recover_main_host BOOLEAN DEFAULT TRUE,
    support_whatsapp VARCHAR(50) DEFAULT '0530782237',
    store_url VARCHAR(255) DEFAULT 'https://digimax2027.com',
    admin_username VARCHAR(80) DEFAULT 'admin',
    admin_password_hash VARCHAR(255) NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS servers (
    id SERIAL PRIMARY KEY,
    server_name VARCHAR(120) NOT NULL,
    main_host VARCHAR(255) NOT NULL,
    backup_host_1 VARCHAR(255) DEFAULT '',
    backup_host_2 VARCHAR(255) DEFAULT '',
    backup_host_3 VARCHAR(255) DEFAULT '',
    backup_host_4 VARCHAR(255) DEFAULT '',
    backup_host_5 VARCHAR(255) DEFAULT '',
    backup_host_6 VARCHAR(255) DEFAULT '',
    active_host_index SMALLINT DEFAULT 0,
    host_statuses JSONB DEFAULT '[]'::jsonb,
    is_active BOOLEAN DEFAULT TRUE,
    is_demo BOOLEAN DEFAULT FALSE,
    priority INT DEFAULT 1,
    last_checked_at TIMESTAMPTZ NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS activation_codes (
    id SERIAL PRIMARY KEY,
    code VARCHAR(40) UNIQUE NOT NULL,
    server_id INT NOT NULL REFERENCES servers(id) ON DELETE CASCADE,
    xtream_username VARCHAR(120) NOT NULL,
    xtream_password VARCHAR(120) NOT NULL,
    customer_name VARCHAR(120) DEFAULT '',
    device_id VARCHAR(160) NULL,
    max_devices SMALLINT DEFAULT 1,
    expires_at TIMESTAMPTZ NULL,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'expired', 'banned')),
    notes TEXT DEFAULT '',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS teams (
    id SERIAL PRIMARY KEY,
    name_ar VARCHAR(100) NOT NULL,
    name_en VARCHAR(100) NOT NULL,
    topic_key VARCHAR(80) UNIQUE NOT NULL,
    league VARCHAR(100) NOT NULL,
    badge_emoji VARCHAR(16) DEFAULT '⚽',
    logo_url VARCHAR(255) DEFAULT '',
    is_active BOOLEAN DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS matches (
    id SERIAL PRIMARY KEY,
    home_team VARCHAR(100) NOT NULL,
    away_team VARCHAR(100) NOT NULL,
    home_team_topic VARCHAR(80) NOT NULL,
    away_team_topic VARCHAR(80) NOT NULL,
    league_name VARCHAR(120) NOT NULL,
    match_time TIMESTAMPTZ NOT NULL,
    channel_keyword VARCHAR(120) NOT NULL,
    status VARCHAR(20) DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'live', 'finished')),
    score VARCHAR(20) DEFAULT '0 - 0',
    is_featured BOOLEAN DEFAULT FALSE,
    notify_sent BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS offers_events (
    id SERIAL PRIMARY KEY,
    title VARCHAR(180) NOT NULL,
    subtitle TEXT NOT NULL,
    badge_text VARCHAR(60) DEFAULT 'عرض خاص',
    category VARCHAR(20) DEFAULT 'offer' CHECK (category IN ('offer', 'event', 'announcement')),
    cta_text VARCHAR(80) DEFAULT 'اطلب الآن',
    cta_url VARCHAR(255) DEFAULT '',
    image_url VARCHAR(255) DEFAULT '',
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS notifications (
    id SERIAL PRIMARY KEY,
    title VARCHAR(180) NOT NULL,
    body TEXT NOT NULL,
    target_topic VARCHAR(80) DEFAULT 'all',
    type VARCHAR(20) DEFAULT 'match' CHECK (type IN ('match', 'offer', 'event', 'system')),
    channel_keyword VARCHAR(120) DEFAULT '',
    action_url VARCHAR(255) DEFAULT '',
    created_at TIMESTAMPTZ DEFAULT NOW()
);
