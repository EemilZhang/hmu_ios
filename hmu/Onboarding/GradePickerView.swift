//
//  GradePickerView.swift
//  hmu
//

import SwiftUI

struct GradePickerView: View {
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]
    
    @State private var selectedGrade: Int? = nil
    
    var body: some View {
        ZStack {
            OnboardingBackButton { if !path.isEmpty { path.removeLast() } }
     
            
            VStack(spacing: 32) {

                Text("What grade are\nyou in?")
                    .font(.title)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.white)
                    .padding(.top, 64)
                
                VStack(spacing: 12) {
                    ForEach(9...12, id: \.self) { grade in
                        GradeButton(
                            grade: grade,
                            isSelected: selectedGrade == grade,
                            onTap: {
                                selectedGrade = grade
                                vm.grade = grade
                            }
                        )
                    }
                    GradeButton(
                        title: "I’m not in High School",
                        isSelected: selectedGrade == 0,
                        onTap: {
                            selectedGrade = 0
                            vm.grade = 0
                        }
                    )
                }
                .padding(.horizontal, 24)
                
                Spacer()
                
                Button(action: {
                    if selectedGrade != nil {
                        path.append(.school)
                    }
                }) {
                    Text("Next")
                        .fontWeight(.bold)
                        .font(.title2)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .foregroundColor(selectedGrade == nil ? Color.white.opacity(0.85) : .white)
                }
                .background(selectedGrade == nil ? Color("MainAccent").opacity(0.5) : Color("MainAccent"))
                .foregroundColor(.white)
                .cornerRadius(100)
                .padding(.horizontal)
                .disabled(selectedGrade == nil)
            }
        }.navigationBarBackButtonHidden(true)

    }
}

private struct GradeButton: View {
    var grade: Int?
    var title: String?
    var isSelected: Bool
    var onTap: () -> Void

    private var displayText: String {
        if let grade = grade { return "Grade \(grade)" }
        return title ?? ""
    }

    private var classYear: String? {
        guard let grade = grade else { return nil }
        let thisYear = Calendar.current.component(.year, from: .now)
        return "Class of \(thisYear + (12 - grade))"
    }

    var body: some View {
        HStack(spacing: 12) {
            RadioIndicator(isSelected: isSelected, tint: Color("MainAccent"))

            Text(displayText)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(isSelected ? .black : .white)

            Spacer()

            if let year = classYear {
                Text(year)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(isSelected ? .gray : .white.opacity(0.85))
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 56)
        .frame(maxWidth: .infinity)
        .background(isSelected ? Color.white : Color.white.opacity(0.12))
        .overlay(
            RoundedRectangle(cornerRadius: 64)
                .stroke(Color.white.opacity(isSelected ? 0 : 0.5), lineWidth: isSelected ? 0 : 1)
        )
        .cornerRadius(64)
        .shadow(color: isSelected ? Color.black.opacity(0.12) : .clear, radius: 8, x: 0, y: 3)
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
    }
}

private struct RadioIndicator: View {
    var isSelected: Bool
    var tint: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(isSelected ? tint : Color.white.opacity(0.9), lineWidth: 1)
                .frame(width: 16, height: 16)

            Circle()
                .fill(tint)
                .frame(width: 12, height: 12)
                .opacity(isSelected ? 1 : 0)
        }
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}



// ────────── Preview
#Preview {
    PreviewScaffold {
        GradePickerView(path: .constant([]))
            .environmentObject(RegistrationViewModel())
    }
}
