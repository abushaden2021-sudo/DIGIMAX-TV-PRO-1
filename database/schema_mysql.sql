-- =========================================================
-- DIGIMAX TV PRO - MySQL Database Schema
-- =========================================================

CREATE DATABASE IF NOT EXISTS digimax_tv_pro CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE digimax_tv_pro;

-- 1. جدول الإعدادات العامة للوحة والتطبيق
CREATE TABLE app_settings (
    id INT PRIMARY KEY DEFAULT 1,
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
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

-- 2. جدول السيرفرات (عدد غير محدود + هوست رئيسي + 6 هوستات احتياطية)
CREATE TABLE servers (
    id INT AUTO_INCREMENT PRIMARY KEY,
    server_name VARCHAR(120) NOT NULL,
    main_host VARCHAR(255) NOT NULL,
    backup_host_1 VARCHAR(255) DEFAULT '',
    backup_host_2 VARCHAR(255) DEFAULT '',
    backup_host_3 VARCHAR(255) DEFAULT '',
    backup_host_4 VARCHAR(255) DEFAULT '',
    backup_host_5 VARCHAR(255) DEFAULT '',
    backup_host_6 VARCHAR(255) DEFAULT '',
    active_host_index TINYINT DEFAULT 0 COMMENT '0 = Main, 1..6 = Backup',
    host_statuses JSON NULL,
    is_active BOOLEAN DEFAULT TRUE,
    is_demo BOOLEAN DEFAULT FALSE,
    priority INT DEFAULT 1,
    last_checked_at DATETIME NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

-- 3. جدول أكواد التفعيل (دخول بكود أكتف فقط)
CREATE TABLE activation_codes (
    id INT AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(40) UNIQUE NOT NULL,
    server_id INT NOT NULL,
    xtream_username VARCHAR(120) NOT NULL,
    xtream_password VARCHAR(120) NOT NULL,
    customer_name VARCHAR(120) DEFAULT '',
    device_id VARCHAR(160) NULL,
    max_devices TINYINT DEFAULT 1,
    expires_at DATETIME NULL,
    status ENUM('active', 'expired', 'banned') DEFAULT 'active',
    notes TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (server_id) REFERENCES servers(id) ON DELETE CASCADE
);

-- 4. جدول الفرق الرياضية (لاختيار الفريق المفضل للعميل)
CREATE TABLE teams (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name_ar VARCHAR(100) NOT NULL,
    name_en VARCHAR(100) NOT NULL,
    topic_key VARCHAR(80) UNIQUE NOT NULL,
    league VARCHAR(100) NOT NULL,
    badge_emoji VARCHAR(16) DEFAULT '⚽',
    logo_url VARCHAR(255) DEFAULT '',
    is_active BOOLEAN DEFAULT TRUE
);

-- 5. جدول المباريات وربطها بقناة البث
CREATE TABLE matches (
    id INT AUTO_INCREMENT PRIMARY KEY,
    home_team VARCHAR(100) NOT NULL,
    away_team VARCHAR(100) NOT NULL,
    home_team_topic VARCHAR(80) NOT NULL,
    away_team_topic VARCHAR(80) NOT NULL,
    league_name VARCHAR(120) NOT NULL,
    match_time DATETIME NOT NULL,
    channel_keyword VARCHAR(120) NOT NULL COMMENT 'كلمة البحث التلقائي عن القناة داخل الهوست',
    status ENUM('upcoming', 'live', 'finished') DEFAULT 'upcoming',
    score VARCHAR(20) DEFAULT '0 - 0',
    is_featured BOOLEAN DEFAULT FALSE,
    notify_sent BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 6. جدول العروض والأحداث المهمة داخل التطبيق
CREATE TABLE offers_events (
    id INT AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(180) NOT NULL,
    subtitle TEXT NOT NULL,
    badge_text VARCHAR(60) DEFAULT 'عرض خاص',
    category ENUM('offer', 'event', 'announcement') DEFAULT 'offer',
    cta_text VARCHAR(80) DEFAULT 'اطلب الآن',
    cta_url VARCHAR(255) DEFAULT '',
    image_url VARCHAR(255) DEFAULT '',
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 7. جدول الإشعارات (داخل التطبيق + FCM)
CREATE TABLE notifications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(180) NOT NULL,
    body TEXT NOT NULL,
    target_topic VARCHAR(80) DEFAULT 'all' COMMENT 'all أو topic_key لفريق محدد',
    type ENUM('match', 'offer', 'event', 'system') DEFAULT 'match',
    channel_keyword VARCHAR(120) DEFAULT '',
    action_url VARCHAR(255) DEFAULT '',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
