import Foundation

enum PermissionGate {
    enum Action {
        case createFamily
        case inviteMembers
        case removeMembers
        case editAnyEvent
        case editOwnEvent
        case createChore
        case editChore
        case completeAssignedChore
        case approveChorePhoto
        case createOwnTodo
        case assignTodoToOthers
        case editShoppingList
        case viewLeaderboard
        case setRewardConversions
        case changeFamilySettings
        case editAnyMember
        case editAnyList
        case sendNudge
    }

    static func can(_ action: Action, as role: Member.Role) -> Bool {
        switch action {
        case .createFamily,
             .inviteMembers,
             .removeMembers,
             .createChore,
             .editChore,
             .approveChorePhoto,
             .assignTodoToOthers,
             .setRewardConversions,
             .changeFamilySettings,
             .editAnyMember,
             .editAnyList,
             .sendNudge:
            return role == .parent

        case .editAnyEvent:
            return role == .parent || role == .adult

        case .editOwnEvent,
             .createOwnTodo,
             .completeAssignedChore,
             .editShoppingList,
             .viewLeaderboard:
            return true
        }
    }
}
