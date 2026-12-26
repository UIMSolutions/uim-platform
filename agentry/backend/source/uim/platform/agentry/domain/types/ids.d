/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.types.ids;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Strongly-typed identifier for a Mobile Application.
struct MobileApplicationId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for an App Definition.
struct AppDefinitionId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for an App Version.
struct AppVersionId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a MobileDevice.
struct DeviceId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a Sync Session.
struct SyncSessionId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a Backend Connection.
struct BackendConnectionId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a Deployment.
struct DeploymentId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for an element of the application metadata.
struct MetadataObjectId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a client data table.
struct DataTableId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a transmit configuration.
struct TransmitConfigurationId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a client transaction.
struct ClientTransactionId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a push message.
struct PushMessageId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a user (the user name).
struct UserAccountId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a role.
struct RoleId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a registered tenant.
struct TenantEntryId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a notification.
struct NotificationId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for an audit log entry.
struct AuditEntryId {
    mixin(IdStringTemplate);
}

/// Strongly-typed identifier for a stored file.
struct StoredFileId {
    mixin(IdStringTemplate);
}

/// The text of an identifier, "" if it is unassigned (the framework's typed
/// TenantId / UserId throw on access to an unassigned value).
string idText(TId)(const TId id) {
    return id.isNull ? "" : id.value;
}

/// UserId from optional text: "" gives the unassigned id.
UserId userIdOf(string value) {
    return value.length ? UserId(value) : UserId.init;
}

/// TenantId from optional text: "" gives the unassigned id.
TenantId tenantIdOf(string value) {
    return value.length ? TenantId(value) : TenantId.init;
}

///
unittest {
    assert(userIdOf("").isNull && userIdOf("").idText == "");
    assert(userIdOf("ada").idText == "ada" && tenantIdOf("t1").idText == "t1");
}
