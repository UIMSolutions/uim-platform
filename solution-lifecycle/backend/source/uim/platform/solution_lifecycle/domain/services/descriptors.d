/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The deployment descriptor of an MTA (mtad.yaml, sent as JSON) and
/// extension descriptors (.mtaext, as JSON). Checks what a deployer would
/// refuse: id, version, unique module names and unresolved requirements.
module uim.platform.solution_lifecycle.domain.services.descriptors;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

struct MtaDescriptor {
  string id;
  string version_;
  string description;
  MtaModule[] modules;
  string[] provided; /// interfaces of all modules
  string[] resources; /// services and configurations the MTA requires
}

enum size_t maxModules = 200;

/// `provides`/`requires` entries are names or objects with a name.
private string[] namesOf(Json j, string member) @trusted {
  string[] names;
  if (member in j && j[member].type == Json.Type.array)
    foreach (item; j[member].get!(Json[])) {
      auto name = item.type == Json.Type.string ? item.get!string.strip : memberText(item, "name").strip;
      if (name.length == 0)
        throw SolutionLifecycleException.invalid("error.descriptorName", member);
      if (!names.canFind(name))
        names ~= name;
    }
  return names;
}

private Json[] objectsOf(Json j, string member) @trusted {
  Json[] items;
  if (member !in j)
    return items;
  if (j[member].type != Json.Type.array)
    throw SolutionLifecycleException.invalid("error.descriptorList", member);
  foreach (item; j[member].get!(Json[])) {
    if (item.type != Json.Type.object || memberText(item, "name").strip.length == 0)
      throw SolutionLifecycleException.invalid("error.descriptorName", member);
    items ~= item;
  }
  return items;
}

MtaDescriptor parseDescriptor(string text) {
  auto j = requireJson(text, JsonKind.object, "descriptor");
  MtaDescriptor d;
  if (!j.isObject)
    return d;
  d.id = memberText(j, "ID").strip;
  if (d.id.length == 0)
    d.id = memberText(j, "id").strip;
  d.version_ = memberText(j, "version").strip;
  d.description = memberText(j, "description").strip;
  requireMtaId(d.id);
  requireVersion(d.version_);
  foreach (r; objectsOf(j, "resources"))
    d.resources ~= memberText(r, "name").strip;
  d.resources = d.resources.sort.uniq.array;
  auto modules = objectsOf(j, "modules");
  if (modules.length > maxModules)
    throw SolutionLifecycleException.invalid("error.range", "@field.modules", "0", maxModules.to!string);
  foreach (m; modules) {
    MtaModule item;
    item.name = memberText(m, "name").strip;
    requireMaxLength(item.name, 200, "modules");
    if (d.modules.any!(x => x.name == item.name))
      throw SolutionLifecycleException.invalid("error.descriptorDuplicate", item.name);
    item.moduleType = memberText(m, "type").strip;
    item.providedInterfaces = namesOf(m, "provides");
    item.requiredDependencies = namesOf(m, "requires");
    foreach (p; item.providedInterfaces)
      if (!d.provided.canFind(p))
        d.provided ~= p;
    d.modules ~= item;
  }
  foreach (m; d.modules)
    foreach (r; m.requiredDependencies)
      if (!d.provided.canFind(r) && !d.resources.canFind(r) && !d.modules.any!(x => x.name == r))
        throw SolutionLifecycleException.invalid("error.descriptorUnresolved", m.name, r);
  return d;
}

/// An extension descriptor is a JSON object; "extends" must name the MTA.
void requireExtension(string text, string mtaId) {
  auto j = requireJson(text, JsonKind.object, "extensionDescriptor");
  if (!j.isObject)
    return;
  auto extends_ = memberText(j, "extends").strip;
  if (extends_.length && extends_ != mtaId)
    throw SolutionLifecycleException.invalid("error.extensionTarget", extends_, mtaId);
}

///
unittest {
  auto d = parseDescriptor(`{"ID": "shop", "version": "1.2.0", "modules": [
    {"name": "srv", "type": "nodejs", "provides": [{"name": "srv-api"}], "requires": [{"name": "db"}]},
    {"name": "ui", "type": "html5", "requires": ["srv-api"]}], "resources": [{"name": "db", "type": "hana"}]}`);
  assert(d.id == "shop" && d.modules.length == 2 && d.provided == ["srv-api"] && d.resources == ["db"]);
  assert(parseDescriptor("").id == "");
  foreach (bad; [`{"version": "1.0.0"}`, `{"ID": "a", "version": "x"}`, `{"ID": "a", "version": "1.0.0", "modules": {}}`,
      `{"ID": "a", "version": "1.0.0", "modules": [{"type": "x"}]}`,
      `{"ID": "a", "version": "1.0.0", "modules": [{"name": "m"}, {"name": "m"}]}`,
      `{"ID": "a", "version": "1.0.0", "modules": [{"name": "m", "requires": ["nothing"]}]}`])
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { parseDescriptor(bad); }), bad);
  requireExtension(`{"extends": "shop"}`, "shop");
  requireExtension("", "shop");
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { requireExtension(`{"extends": "other"}`, "shop"); }));
}
