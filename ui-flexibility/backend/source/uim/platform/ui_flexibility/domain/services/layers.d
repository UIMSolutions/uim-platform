/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Rules of the flexibility layers: order of application and the scope a
/// caller needs to maintain content of a layer.
module uim.platform.ui_flexibility.domain.services.layers;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// Position of a layer (VENDOR = 0 … USER = 4): content is applied in this order.
int layerRank(FlexLayer layer) pure {
  final switch (layer) {
  case FlexLayer.vendor:
    return 0;
  case FlexLayer.partner:
    return 1;
  case FlexLayer.customerBase:
    return 2;
  case FlexLayer.customer:
    return 3;
  case FlexLayer.user:
    return 4;
  }
}

/// The scope needed to create, change or delete content of the layer:
/// USER → Personalize, CUSTOMER → Adapt, delivered layers → Manage.
string layerScope(FlexLayer layer) pure {
  final switch (layer) {
  case FlexLayer.user:
    return personalizeScope;
  case FlexLayer.customer:
    return adaptScope;
  case FlexLayer.vendor:
  case FlexLayer.partner:
  case FlexLayer.customerBase:
    return manageScope;
  }
}

/// True for the layers delivered with the app (not adapted at runtime).
bool isDeliveredLayer(FlexLayer layer) pure {
  return layerRank(layer) < layerRank(FlexLayer.customer);
}

/// Order content by layer, then creation (then id): the SAPUI5 apply order.
bool appliesBefore(E)(const E a, const E b) {
  auto ra = layerRank(a.layer), rb = layerRank(b.layer);
  if (ra != rb)
    return ra < rb;
  if (a.createdAt != b.createdAt)
    return a.createdAt < b.createdAt;
  return a.id.value < b.id.value;
}

///
unittest {
  assert(layerRank(FlexLayer.vendor) < layerRank(FlexLayer.customer) && layerRank(FlexLayer.user) == 4);
  assert(layerScope(FlexLayer.user) == personalizeScope && layerScope(FlexLayer.customer) == adaptScope);
  assert(layerScope(FlexLayer.partner) == manageScope && isDeliveredLayer(FlexLayer.customerBase));
  assert(!isDeliveredLayer(FlexLayer.customer));
  FlexChange a, b;
  a.layer = FlexLayer.user;
  b.layer = FlexLayer.vendor;
  b.createdAt = 99;
  assert(appliesBefore(b, a) && !appliesBefore(a, b));
}
