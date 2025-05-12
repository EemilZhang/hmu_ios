//
//  GradePickerView.swift
//  hmu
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

/// Centred grade row with “CLASS OF …”.
private struct GradeRow: View {
    let grade: Int
    let onSelect: () -> Void
    
    private var classYear: String {
        let thisYear = Calendar.current.component(.year, from: .now)
        return String(thisYear + (12 - grade))
    }
    
    var body: some View {
        Button(action: onSelect) {
            ZStack {
                Text("Grade \(grade)")
                    .font(.system(size: 17, weight: .semibold))
                
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("CLASS OF")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.secondary)
                        Text(classYear)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                    .padding(.trailing, 20)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Centred banner row (“Not in High School”).
private struct BannerRow: View {
    let title: String
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            Text(title)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, minHeight: 60)
        }
        .buttonStyle(.plain)
    }
}

// ────────── Main view
struct GradePickerView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]
    
    private let cornerRadius: CGFloat = 16   // rounded top corners
    private let overlap: CGFloat      = 16   // same value → corners fully visible
    
    var body: some View {
        ZStack(alignment: .top) {

            Color.clear.frame(height: 64)    // ⬅︎ spacer you can tune
            Divider()
            
            VStack(spacing: 0) {
               
                
                HStack {
                    Text("HIGH SCHOOL")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(.horizontal)
                .frame(height: 28)
                .background(Color(uiColor: .systemGray6))
                
                Divider()
                
                ForEach(9...12, id: \.self) { grade in
                    GradeRow(grade: grade) {
                        vm.grade = grade
                        path.append(.school)
                    }
                    Divider()
                }
                
                BannerRow(title: "Not in High School") {
                    vm.grade = 0
                    path.append(.school)
                }
                
                Spacer(minLength: 0)
            }
            .background(Color.white)
            .clipShape(TopCorners(radius: cornerRadius))
            .shadow(color: Color.black.opacity(0.22), radius: 8, x: 0, y: 8)
            //.padding(.top, 6)
            .ignoresSafeArea(edges: .bottom)       // covers home indicator
        }
        
        // Blue navigation bar
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { path.removeLast() } label: {
                    Image(systemName: "chevron.left").fontWeight(.bold)
                }
                .foregroundColor(.white)
            }
            ToolbarItem(placement: .principal) {
                Text("What grade are you in ?")
                    .font(.headline.weight(.bold))
                    .foregroundColor(.white)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { /* info */ } label: {
                    Image(systemName: "info.circle.fill").imageScale(.large)
                }
                .foregroundColor(.white)
            }
        }
    }
}

// ────────── Preview
#Preview {
    PreviewScaffold {
        GradePickerView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
