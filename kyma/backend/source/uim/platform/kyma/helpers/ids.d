/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Text access to strongly typed ids. The framework's ids (TenantId, UserId, …)
/// throw when an unassigned value is read or an empty text is assigned; at the
/// boundaries (JSON, headers, messages) "" stands for "not assigned".
module uim.platform.kyma.helpers.ids;

@safe:

/// The text of an id, "" if it is unassigned.
string idText(TId)(const TId id) {
  return id.isNull ? "" : id.value;
}

/// An id from text; "" gives the unassigned id.
TId idOf(TId)(string text) {
  return text.length == 0 ? TId.init : TId(text);
}
