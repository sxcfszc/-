-- Reference only. Do not apply over an existing database.
CREATE TABLE `portfolio` (
	`id` integer PRIMARY KEY NOT NULL,
	`version` integer NOT NULL,
	`records` text NOT NULL,
	`updated` text NOT NULL
);

ALTER TABLE `portfolio` ADD `meta` text;
CREATE TABLE `ir_roster` (
	`page` integer PRIMARY KEY NOT NULL,
	`codes` text NOT NULL,
	`updated` text NOT NULL
);

CREATE TABLE IF NOT EXISTS scout_notes(code TEXT PRIMARY KEY,body TEXT,stamp INTEGER);
CREATE TABLE IF NOT EXISTS scout_usage(code TEXT PRIMARY KEY,hits INTEGER,last INTEGER);
CREATE TABLE IF NOT EXISTS scout_vault(slot TEXT PRIMARY KEY,stamp INTEGER,version INTEGER,records TEXT,meta TEXT,notes TEXT);
CREATE TABLE IF NOT EXISTS scout_trash(code TEXT PRIMARY KEY,stamp INTEGER,item TEXT,info TEXT,note TEXT);
CREATE TABLE IF NOT EXISTS registration54(code TEXT PRIMARY KEY,body TEXT NOT NULL,expires INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS research46(id TEXT PRIMARY KEY,code TEXT,name TEXT,topic TEXT,priority TEXT,memo TEXT,url TEXT,ocr TEXT,images INTEGER,created INTEGER,updated INTEGER,status TEXT,result TEXT,source TEXT,lease TEXT,tries INTEGER,day TEXT,model TEXT);
CREATE TABLE IF NOT EXISTS files46(id TEXT,idx INTEGER,part INTEGER,body TEXT,PRIMARY KEY(id,idx,part));
CREATE TABLE IF NOT EXISTS history46(id TEXT,stamp INTEGER,detail TEXT,PRIMARY KEY(id,stamp));
CREATE TABLE IF NOT EXISTS scout_backup_key(id INTEGER PRIMARY KEY,secret TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS scout_settings(uid TEXT PRIMARY KEY, config TEXT NOT NULL, stamp INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS scout_sync_lock (id INTEGER PRIMARY KEY, owner TEXT NOT NULL, expires INTEGER NOT NULL);
