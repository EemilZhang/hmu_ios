//
//  SchoolPickerView.swift
//  hmu
//
//  Created by Eemil Zhang on 07/05/2025.
//  Updated by ChatGPT on 11/05/2025 – search bar sits inside the sheet.
//

import SwiftUI

// ────────── Helpers
/// Rounds only the top-left / top-right corners of the white sheet.
private struct TopCorners: Shape {
    var radius: CGFloat = 16
    func path(in rect: CGRect) -> Path {
        let bezier = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.topLeft, .topRight],
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(bezier.cgPath)
    }
}

/// Compact iOS-style search bar used inside the sheet.
private struct SearchBarRow: View {
    @Binding var text: String
    
    var body: some View {
        HStack {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search schools", text: $text)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                
                if !text.isEmpty {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(8)
            .background(Color(.systemGroupedBackground))
            .cornerRadius(10)
        }
        .padding(.horizontal)
        .frame(height: 44)
        .background(Color(uiColor: .systemGray6))
    }
}

// ────────── Main view
struct SchoolPickerView: View {
    // MARK: – Environment & Routing
    @EnvironmentObject private var vm: RegistrationViewModel
    @Binding var path: [Route]
    @Environment(\.dismiss) private var dismiss
    
    // MARK: – Search / Selection
    @State private var searchText = ""
    @State private var selected: School?
    
    // MARK: – Data (placeholder)
    private let schools: [School] = [
        School(name: "James Logan High School",     logoSystemName: "l.circle.fill",   studentCount: 84),
        School(name: "Berkeley High School",        logoSystemName: "b.circle.fill",   studentCount: 83),
        School(name: "Castro Valley High School",   logoSystemName: "c.circle.fill",   studentCount: 64),
        School(name: "Lowell High School",          logoSystemName: "l.circle.fill",   studentCount: 60),
        School(name: "California High School",      logoSystemName: "building.columns", studentCount: 55),
        School(name: "Dougherty Valley High School",logoSystemName: "d.circle.fill",   studentCount: 53),
        School(name: "San Leandro High School",     logoSystemName: "s.circle.fill",   studentCount: 53),
        School(name: "Monte Vista High School",     logoSystemName: "m.circle.fill",   studentCount: 46),
        School(name: "Carlmont High School",        logoSystemName: "building.2",      studentCount: 45)
    ]
    
    private var filteredSchools: [School] {
        guard !searchText.isEmpty else { return schools }
        return schools.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }
    
    // MARK: – Layout constants
    private let cornerRadius: CGFloat = 16
    
    var body: some View {
        ZStack(alignment: .top) {
            
            Color.clear.frame(height: 64)  // spacer below the blue nav-bar
            Divider()
            
            // ────────── Sheet
            VStack(spacing: 0) {
                
                // In-sheet search bar
                SearchBarRow(text: $searchText)
                Divider()
                
                // School list
                List(selection: $selected) {
                    ForEach(filteredSchools) { school in
                        SchoolRow(school: school)
                            .contentShape(Rectangle())
                            .onTapGesture { vm.school = school.name; path.append(.phone) }
                            .listRowSeparator(.visible)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)   // keeps rows on white sheet
                
                Divider()
                
                // Footer CTA
                Button {
                    // TODO: push survey / email screen or open external form
                    vm.school = "other"
                    path.append(.phone)
                } label: {
                    Text("Can’t find my school")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .contentShape(Rectangle())
                }
                .background(Color(uiColor: .systemGray6))
                .foregroundStyle(Color(uiColor: .systemGray))
            }
            .background(Color.white)
            .clipShape(TopCorners(radius: cornerRadius))
            
            .ignoresSafeArea(edges: .bottom)   // sheet slides over home indicator
        }
        
        // ────────── Blue navigation bar
        .shadow(color: Color.black.opacity(0.22), radius: 8, x: 0, y: 8)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { path.removeLast() } label: {
                    Image(systemName: "chevron.left").fontWeight(.bold)
                }
                .foregroundColor(.white)
            }
            ToolbarItem(placement: .principal) {
                Text("Which school do you attend?")
                    .font(.headline.weight(.bold))
                    .foregroundColor(.white)
            }
        }
    }
}

// MARK: – Individual list row
private struct SchoolRow: View {
    let school: School
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: school.logoSystemName)
                .resizable()
                .scaledToFit()
                .frame(width: 44, height: 44)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color(.quaternaryLabel)))
            
            VStack(alignment: .leading, spacing: 2) {
                Text(school.name)
                    .font(.system(size: 17, weight: .semibold))
                Text("CA")
                    .font(.footnote)
                    .foregroundStyle(Color(.secondaryLabel))
            }
            
            Spacer(minLength: 0)
            
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(school.studentCount)")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color("AccentBlue"))
                Text("MEMBERS")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Color(.secondaryLabel))
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: – Preview
#Preview {
    NavigationStack {
        SchoolPickerView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
