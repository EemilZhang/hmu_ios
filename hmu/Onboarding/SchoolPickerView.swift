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
    var radius: CGFloat = 40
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
                
                TextField("Search", text: $text)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .font(.title3)
                
                if !text.isEmpty {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.title3)
            }
            .padding(8)
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(Color(uiColor: .systemGray6))
            .cornerRadius(40)
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 0)
        .background(.white)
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
        School(name: "James Logan High School",     logoSystemName: "HSLOGO_JamesLogan",   studentCount: 84),
        School(name: "Berkeley High School",        logoSystemName: "HSLOGO_Berkeley",   studentCount: 83),
        School(name: "Castro Valley High School",   logoSystemName: "HSLOGO_CastroValley",   studentCount: 64),
        School(name: "Lowell High School",          logoSystemName: "HSLOGO_Lowell",   studentCount: 60),
        School(name: "California High School",      logoSystemName: "HSLOGO_California", studentCount: 55),
        School(name: "Dougherty Valley High School",logoSystemName: "HSLOGO_DoughertyValley",   studentCount: 53),
        School(name: "San Leandro High School",     logoSystemName: "HSLOGO_SanLeandro",   studentCount: 53),
        School(name: "Monte Vista High School",     logoSystemName: "HSLOGO_MonteVista",   studentCount: 46),
        School(name: "Carlmont High School",        logoSystemName: "HSLOGO_Carlmont",      studentCount: 45)
    ]
    
    private var filteredSchools: [School] {
        guard !searchText.isEmpty else { return schools }
        return schools.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }
    
    // MARK: – Layout constants
    private let cornerRadius: CGFloat = 40
    
    var body: some View {
        ZStack {
            OnboardingBackButton { if !path.isEmpty { path.removeLast() } }
            VStack(spacing: 0) {
            
            Text("Pick your school")
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(.white)
                .padding(.top, 64)
                .padding(.bottom, 20)
        
            // ────────── Sheet
            VStack(spacing: 0) {
                
                // In-sheet search bar
                SearchBarRow(text: $searchText)
                
                // School list
                List(selection: $selected) {
                    ForEach(Array(filteredSchools.enumerated()), id: \.element.id) { index, school in
                        SchoolRow(school: school)
                            .contentShape(Rectangle())
                            .onTapGesture { vm.school = school.name; path.append(.fname) }
                            .listRowSeparator(index == 0 ? .hidden : .visible)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(.white)
                .padding(.top, 0)
                
                Divider()
                
                // Footer CTA
                Button {
                    // TODO: push survey / email screen or open external form
                    vm.school = "other"
                    path.append(.fname)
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
            .clipShape(TopCorners(radius: cornerRadius))
            
            .ignoresSafeArea(edges: .bottom)   // sheet slides over home indicator
            }
        }
        
        // ────────── Blue navigation bar
        .navigationBarBackButtonHidden(true)
    }
}

private struct SchoolRow: View {
    let school: School
    
    var body: some View {
        HStack(spacing: 16) {
            Image(school.logoSystemName)
                .resizable()
                .scaledToFit()
                .frame(width: 60, height: 60)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color(.quaternaryLabel), lineWidth: 1))

            VStack(alignment: .leading, spacing: 2) {
                Text(school.name)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text("LA, California")
                    .font(.system(size: 16, weight: .light))
                    .foregroundColor(Color(.secondaryLabel))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            
            Spacer()
            
            VStack(spacing: 2) {
                Text("\(school.studentCount)")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color("MainBackground"))
                Text("Members")
                    .font(.system(size: 12, weight: .light))
                    .foregroundColor(Color(.secondaryLabel))
            }
        }
        .padding(.vertical, 8)
    }
}


// MARK: – Preview
#Preview {
    PreviewScaffold {
        SchoolPickerView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
