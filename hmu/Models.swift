//
//  School.swift
//  hmu
//
//  Created by Eemil Zhang on 07/05/2025.
//


import Foundation
import SwiftUI

struct School: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let logoSystemName: String
    let studentCount: Int
}

enum Gender: String, CaseIterable, Identifiable {
    case male = "Male", female = "Female", nonBinary = "Non-binary"
    var id: String { rawValue }
}
