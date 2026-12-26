/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The maintained resources as seen by the HTTP adapters: one small, untyped
/// interface that REST and OData share.
module uim.platform.agentry.presentation.resources;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

interface IResourceAdapter {
  Json[] rows(TenantId tenantId);
  /// Json(null) if it does not exist.
  Json one(TenantId tenantId, string key);
  UsecaseResult create(TenantId tenantId, UserId by, Json body);
  UsecaseResult update(TenantId tenantId, string key, UserId by, Json body);
  UsecaseResult remove(TenantId tenantId, string key, UserId by);
}

class ResourceAdapter(E) : IResourceAdapter {
  protected IManageResource!E usecase;

  this(IManageResource!E usecase) {
    this.usecase = usecase;
  }

  Json[] rows(TenantId tenantId) {
    return usecase.list(tenantId).map!(e => entityToPayload(e)).array;
  }

  Json one(TenantId tenantId, string key) {
    auto e = usecase.get(tenantId, key);
    return e.isNull ? Json(null) : entityToPayload(e);
  }

  UsecaseResult create(TenantId tenantId, UserId by, Json body) {
    E e;
    readEntity(e, body, true);
    e.tenantId = tenantId;
    return usecase.create(e, by);
  }

  UsecaseResult update(TenantId tenantId, string key, UserId by, Json body) {
    auto e = usecase.get(tenantId, key);
    if (e.isNull)
      return UsecaseResult(false, key, "'" ~ key ~ "' not found", 404);
    readEntity(e, body, false);
    return usecase.update(e, by);
  }

  UsecaseResult remove(TenantId tenantId, string key, UserId by) {
    return usecase.remove(tenantId, key, by);
  }
}

/// All generic resources by entity set name.
IResourceAdapter[string] resourceAdapters(AgentryPorts ports) {
  IResourceAdapter[string] a;
  a["MetadataObjects"] = new ResourceAdapter!MetadataObject(ports.metadataObjects);
  a["DataTables"] = new ResourceAdapter!DataTable(ports.dataTables);
  a["TransmitConfigurations"] = new ResourceAdapter!TransmitConfiguration(ports.transmitConfigurations);
  a["ClientTransactions"] = new ResourceAdapter!ClientTransaction(ports.clientTransactions);
  a["PushMessages"] = new ResourceAdapter!PushMessage(ports.pushMessages);
  a["Files"] = new ResourceAdapter!StoredFile(ports.files);
  a["Users"] = new ResourceAdapter!UserAccount(ports.users);
  a["Roles"] = new ResourceAdapter!Role(ports.roles);
  a["Tenants"] = new ResourceAdapter!TenantEntry(ports.tenants);
  a["AuditLog"] = new ResourceAdapter!AuditEntry(ports.auditLog);
  return a;
}

/// "MetadataObjects" → "metadata-objects"
string restSegment(string setName) {
  string s;
  foreach (i, c; setName) {
    if (c >= 'A' && c <= 'Z') {
      if (i)
        s ~= '-';
      s ~= cast(char)(c + 32);
    } else
      s ~= c;
  }
  return s;
}

///
unittest {
  assert(restSegment("MetadataObjects") == "metadata-objects" && restSegment("Users") == "users");
}
