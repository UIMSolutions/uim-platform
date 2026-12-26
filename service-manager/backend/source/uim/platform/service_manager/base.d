/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The shared imports of every module: Phobos, vibe.d JSON and the stable,
/// string based building blocks of uim-framework (OData v4 engine, document
/// stores, token verification, configuration loader, structured logging).
///
/// The framework is imported selectively on purpose: its typed ids and entity
/// mixins are being reworked upstream, so the service keeps its own (see
/// domain.types.ids) and depends only on interfaces that exchange plain
/// strings and JSON.
module uim.platform.service_manager.base;

public {
  import core.time : dur, Duration, MonoTime;
  import std.algorithm;
  import std.array;
  import std.conv : to, ConvException;
  import std.datetime : Clock, Date, DateTime, SysTime, UTC;
  import std.exception : enforce;
  import std.format : format;
  import std.range : iota, retro, walkLength;
  import std.string;
  import std.typecons : Nullable, Tuple, tuple;
  import vibe.data.json : Json, parseJsonString;

  import uim.core.mixins.version_ : ShowModule;

  import uim.service.ports.services.context : RequestContext;
  import uim.service.ports.services.entitysets : EntitySetException, IEntitySetProvider, IActionHandler,
    DelegateEntitySetProvider, DelegateActionHandler;
  import uim.service.ports.storages.documents : IDocumentStore;
  import uim.service.persistence.storages.documents.memory : MemoryDocumentStore;
  import uim.service.persistence.storages.documents.file : FileDocumentStore;
  import uim.service.infrastructure.security.context : ITokenVerifier, Hs256TokenVerifier, resolveRequestContext;
  import uim.service.infrastructure.security.rs256 : Rs256TokenVerifier;
  import uim.service.infrastructure.configuration.loader : loadServiceConfiguration, serviceCredentials;
  import uim.service.infrastructure.logging.structured : logStructured, withRequestLogging;
  import uim.service.presentation.odata.model : Edm, ODataServiceModel, ODataEntitySetDef, ODataComplexTypeDef,
    ODataActionDef;
  import uim.service.presentation.odata.engine : ODataEngine;
  import uim.service.presentation.odata.query : ODataPage, ODataQuery, ODataQueryException;
  import uim.service.presentation.odata.controller : ODataController;
}

/// True if the JSON value is an object.
bool isObject(const Json j) @safe nothrow {
  return j.type == Json.Type.object;
}
