/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Field attributes of the domain entities. They tell the generic mappers,
/// serializers and payload readers how a field may be used, so the rules are
/// declared once — at the field.
module uim.platform.agentry.domain.types.attributes;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Set by the application only; ignored in request payloads.
enum readOnly;

/// Never leaves the backend (password hashes, push tokens …).
enum hidden;

/// Accepted in request payloads, but never stored nor returned (new passwords).
enum writeOnly;
