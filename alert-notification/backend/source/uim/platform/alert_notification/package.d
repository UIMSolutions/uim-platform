/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Alert Notification (in the style of SAP Alert Notification service for
/// SAP BTP): producers send alert events; conditions filter them by type,
/// category, severity, subject, region, the affected resource or tags;
/// subscriptions route the matching events to actions (store for the
/// consumer pull API, e-mail, webhook, Slack, Microsoft Teams, ServiceNow,
/// PagerDuty, Jira) with retries, fallback actions and snoozing — plus the
/// built-in JWT login with users and roles (identity and access management)
/// and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.alert_notification;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.alert_notification.domain;
  import uim.platform.alert_notification.ports;
  import uim.platform.alert_notification.application;
  import uim.platform.alert_notification.persistence;
  import uim.platform.alert_notification.infrastructure;
  import uim.platform.alert_notification.presentation;
}
