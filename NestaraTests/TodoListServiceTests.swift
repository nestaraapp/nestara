import Foundation
import Testing
@testable import Nestara

struct TodoListServiceTests {

    private func makeList(id: String,
                          name: String = "List",
                          kind: ListKind,
                          createdBy: String,
                          assignedTo: [String] = []) -> TodoList {
        TodoList(
            id: id,
            name: name,
            icon: nil,
            accentColor: nil,
            kind: kind,
            createdBy: createdBy,
            assignedTo: assignedTo,
            sortOrder: 0,
            createdAt: nil,
            archived: false
        )
    }

    // MARK: - Visibility split

    @Test func ownerSeesOwnYoursListInYours() {
        let lists = [makeList(id: "1", kind: .yours, createdBy: "alice")]
        let split = TodoListService.split(lists: lists, for: "alice")
        #expect(split.yours.map(\.id) == ["1"])
        #expect(split.assigned.isEmpty)
    }

    @Test func nonOwnerDoesNotSeeYoursList() {
        let lists = [makeList(id: "1", kind: .yours, createdBy: "alice")]
        let split = TodoListService.split(lists: lists, for: "bob")
        #expect(split.yours.isEmpty)
        #expect(split.assigned.isEmpty)
    }

    @Test func ownerSeesOwnAssignedListInYoursOnly() {
        // Owner-created assigned list should appear in yours (creator) and not
        // in assigned (since assigned excludes creator).
        let lists = [
            makeList(id: "1",
                     kind: .assigned,
                     createdBy: "alice",
                     assignedTo: ["alice", "bob"])
        ]
        let split = TodoListService.split(lists: lists, for: "alice")
        #expect(split.yours.map(\.id) == ["1"])
        #expect(split.assigned.isEmpty)
    }

    @Test func assigneeSeesAssignedListInAssigned() {
        let lists = [
            makeList(id: "1",
                     kind: .assigned,
                     createdBy: "alice",
                     assignedTo: ["bob"])
        ]
        let split = TodoListService.split(lists: lists, for: "bob")
        #expect(split.yours.isEmpty)
        #expect(split.assigned.map(\.id) == ["1"])
    }

    @Test func nonAssigneeDoesNotSeeAssignedList() {
        let lists = [
            makeList(id: "1",
                     kind: .assigned,
                     createdBy: "alice",
                     assignedTo: ["bob"])
        ]
        let split = TodoListService.split(lists: lists, for: "carol")
        #expect(split.yours.isEmpty)
        #expect(split.assigned.isEmpty)
    }

    @Test func multiplListsPartitionCorrectly() {
        let lists = [
            makeList(id: "y1", kind: .yours, createdBy: "alice"),
            makeList(id: "y2", kind: .yours, createdBy: "bob"),
            makeList(id: "a1",
                     kind: .assigned,
                     createdBy: "alice",
                     assignedTo: ["bob"]),
            makeList(id: "a2",
                     kind: .assigned,
                     createdBy: "carol",
                     assignedTo: ["alice", "bob"])
        ]
        let split = TodoListService.split(lists: lists, for: "alice")
        #expect(Set(split.yours.compactMap(\.id)) == ["y1", "a1"])
        #expect(split.assigned.map(\.id) == ["a2"])
    }

    // MARK: - Validation

    @Test func validateRejectsEmptyName() {
        let result = TodoListService.validate(name: "  ", kind: .yours, assignedTo: [])
        #expect(result == .nameRequired)
    }

    @Test func validateRejectsYoursWithAssignees() {
        let result = TodoListService.validate(
            name: "Mine",
            kind: .yours,
            assignedTo: ["alice"]
        )
        #expect(result == .yoursCannotAssign)
    }

    @Test func validateRejectsAssignedWithNoAssignees() {
        let result = TodoListService.validate(
            name: "Shared",
            kind: .assigned,
            assignedTo: []
        )
        #expect(result == .assignedNeedsMembers)
    }

    @Test func validateAcceptsYoursWithNoAssignees() {
        let result = TodoListService.validate(
            name: "Mine",
            kind: .yours,
            assignedTo: []
        )
        #expect(result == nil)
    }

    @Test func validateAcceptsAssignedWithMembers() {
        let result = TodoListService.validate(
            name: "Shared",
            kind: .assigned,
            assignedTo: ["alice", "bob"]
        )
        #expect(result == nil)
    }
}
