/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A member of the project of one application. Owners manage the members and may
/// delete the application, editors design, testers build, viewers read.
module uim.platform.build_apps.domain.entities.project_member;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct ProjectMember {
  mixin TenantEntity!ProjectMemberId;

  ApplicationId applicationId;
  UserId userId;
  string displayName;
  string email;
  ProjectRole role = ProjectRole.viewer;
  MemberStatus status = MemberStatus.active;
  string[] permissions; /// free labels of the project
  long invitedAt;
  long joinedAt;

  bool isActive() const {
    return status == MemberStatus.active;
  }

  bool isOwner() const {
    return isActive && role == ProjectRole.owner;
  }

  void validate() const {
    requireId(userId.value, "userId");
    requireMaxLength(displayName, 256, "displayName");
    requireEmail(email);
    foreach (p; permissions)
      requireMaxLength(p, 100, "permissions");
  }
}

/// The project roles that may change the content of an application.
enum ProjectRole[] editorRoles = [ProjectRole.owner, ProjectRole.editor];
/// The project roles that may build it.
enum ProjectRole[] builderRoles = [ProjectRole.owner, ProjectRole.editor, ProjectRole.tester];
/// The project roles that manage the members and delete it.
enum ProjectRole[] ownerRoles = [ProjectRole.owner];

/// Has the user one of the roles in the project (active memberships only)?
bool hasProjectRole(const ProjectMember[] members, string applicationId, string user, const ProjectRole[] roles) {
  return members.any!(m => m.applicationId.value == applicationId && m.userId.value == user && m.isActive
      && roles.canFind(m.role));
}

///
unittest {
  ProjectMember m;
  m.applicationId = ApplicationId("a");
  m.userId = UserId("ada");
  m.role = ProjectRole.editor;
  assert(hasProjectRole([m], "a", "ada", editorRoles) && !hasProjectRole([m], "a", "ada", ownerRoles));
  assert(!hasProjectRole([m], "b", "ada", editorRoles) && !hasProjectRole([m], "a", "bob", editorRoles));
  m.status = MemberStatus.invited;
  assert(!hasProjectRole([m], "a", "ada", editorRoles), "invited members have no rights yet");
}
