"use strict";
var __decorate = (this && this.__decorate) || function (decorators, target, key, desc) {
    var c = arguments.length, r = c < 3 ? target : desc === null ? desc = Object.getOwnPropertyDescriptor(target, key) : desc, d;
    if (typeof Reflect === "object" && typeof Reflect.decorate === "function") r = Reflect.decorate(decorators, target, key, desc);
    else for (var i = decorators.length - 1; i >= 0; i--) if (d = decorators[i]) r = (c < 3 ? d(r) : c > 3 ? d(target, key, r) : d(target, key)) || r;
    return c > 3 && r && Object.defineProperty(target, key, r), r;
};
var __metadata = (this && this.__metadata) || function (k, v) {
    if (typeof Reflect === "object" && typeof Reflect.metadata === "function") return Reflect.metadata(k, v);
};
Object.defineProperty(exports, "__esModule", { value: true });
exports.IpBlocklistEntry = exports.PlatformSetting = exports.AdminAuditLog = exports.AdminUser = void 0;
const typeorm_1 = require("typeorm");
const enums_1 = require("../enums");
const base_entity_1 = require("./base.entity");
let AdminUser = class AdminUser extends base_entity_1.BaseEntity {
    email;
    passwordHash;
    role;
    totpSecret;
    totpEnabled;
    lastLoginAt;
};
exports.AdminUser = AdminUser;
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 255, unique: true }),
    __metadata("design:type", String)
], AdminUser.prototype, "email", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'password_hash', type: 'varchar', length: 255 }),
    __metadata("design:type", String)
], AdminUser.prototype, "passwordHash", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'enum', enum: enums_1.AdminRole }),
    __metadata("design:type", String)
], AdminUser.prototype, "role", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'totp_secret', type: 'varchar', length: 128, nullable: true }),
    __metadata("design:type", Object)
], AdminUser.prototype, "totpSecret", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'totp_enabled', type: 'boolean', default: false }),
    __metadata("design:type", Boolean)
], AdminUser.prototype, "totpEnabled", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'last_login_at', type: 'timestamptz', nullable: true }),
    __metadata("design:type", Object)
], AdminUser.prototype, "lastLoginAt", void 0);
exports.AdminUser = AdminUser = __decorate([
    (0, typeorm_1.Entity)('admin_users')
], AdminUser);
let AdminAuditLog = class AdminAuditLog extends base_entity_1.BaseEntity {
    adminUserId;
    action;
    targetType;
    targetId;
    before;
    after;
    ipAddress;
};
exports.AdminAuditLog = AdminAuditLog;
__decorate([
    (0, typeorm_1.Column)({ name: 'admin_user_id', type: 'uuid' }),
    __metadata("design:type", String)
], AdminAuditLog.prototype, "adminUserId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 64 }),
    __metadata("design:type", String)
], AdminAuditLog.prototype, "action", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'target_type', type: 'varchar', length: 64, nullable: true }),
    __metadata("design:type", Object)
], AdminAuditLog.prototype, "targetType", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'target_id', type: 'uuid', nullable: true }),
    __metadata("design:type", Object)
], AdminAuditLog.prototype, "targetId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'jsonb', nullable: true }),
    __metadata("design:type", Object)
], AdminAuditLog.prototype, "before", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'jsonb', nullable: true }),
    __metadata("design:type", Object)
], AdminAuditLog.prototype, "after", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'ip_address', type: 'varchar', length: 45, nullable: true }),
    __metadata("design:type", Object)
], AdminAuditLog.prototype, "ipAddress", void 0);
exports.AdminAuditLog = AdminAuditLog = __decorate([
    (0, typeorm_1.Entity)('admin_audit_logs'),
    (0, typeorm_1.Index)(['createdAt'])
], AdminAuditLog);
let PlatformSetting = class PlatformSetting extends base_entity_1.BaseEntity {
    key;
    value;
};
exports.PlatformSetting = PlatformSetting;
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 128, unique: true }),
    __metadata("design:type", String)
], PlatformSetting.prototype, "key", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'jsonb' }),
    __metadata("design:type", Object)
], PlatformSetting.prototype, "value", void 0);
exports.PlatformSetting = PlatformSetting = __decorate([
    (0, typeorm_1.Entity)('platform_settings')
], PlatformSetting);
let IpBlocklistEntry = class IpBlocklistEntry extends base_entity_1.BaseEntity {
    cidr;
    reason;
};
exports.IpBlocklistEntry = IpBlocklistEntry;
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 64 }),
    __metadata("design:type", String)
], IpBlocklistEntry.prototype, "cidr", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'text', nullable: true }),
    __metadata("design:type", Object)
], IpBlocklistEntry.prototype, "reason", void 0);
exports.IpBlocklistEntry = IpBlocklistEntry = __decorate([
    (0, typeorm_1.Entity)('ip_blocklist'),
    (0, typeorm_1.Index)(['cidr'], { unique: true })
], IpBlocklistEntry);
//# sourceMappingURL=admin.entity.js.map