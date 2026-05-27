//
//  Item.swift
//  John Calender
//
//  Created by Matthew C. Dolinski on 4/10/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var name: String
    var details: String
    var timestamp: Date
    var isCompleted: Bool
    var completedAt: Date?
    
    init(
        name: String = "New Assignment",
        details: String = "",
        timestamp: Date = .now,
        isCompleted: Bool = false,
        completedAt: Date? = nil
    ) {
        self.name = name
        self.details = details
        self.timestamp = timestamp
        self.isCompleted = isCompleted
        self.completedAt = completedAt
    }
}
