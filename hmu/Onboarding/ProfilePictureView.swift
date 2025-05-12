import SwiftUI
import PhotosUI
import UIKit

struct ImagePicker: UIViewControllerRepresentable {
    enum PickerSource { case camera, library }

    @Environment(\.presentationMode) private var presentationMode
    let source: PickerSource
    @Binding var image: UIImage?

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = source == .camera ? .camera : .photoLibrary
        picker.allowsEditing = true                  // user can crop square if they want
        return picker
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        private let parent: ImagePicker
        init(_ parent: ImagePicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let edited = info[.editedImage] as? UIImage {
                parent.image = edited
            } else if let original = info[.originalImage] as? UIImage {
                parent.image = original
            }
            parent.presentationMode.wrappedValue.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
}

struct ProfilePictureView: View {
    // MARK: – Environment
    @EnvironmentObject var vm: RegistrationViewModel
    @Binding var path: [Route]

    // MARK: – Local state
    @State private var showingCamera = false
    @State private var showingLibrary = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var isUploading = false

    // MARK: – Constants for styling
    private let corner: CGFloat = 26

    var body: some View {
        ZStack {

            VStack(spacing: 50) {

                // Title
                Text("Add a profile photo")
                    .font(.title3).fontWeight(.semibold)
                    .foregroundColor(.white)
                    .padding(.top, 60)       // keep it below the status bar

                // Avatar placeholder / photo
                Group {
                    if let img = vm.profileImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 140, height: 140)
                            .clipShape(Circle())
                            .shadow(radius: 5)
                            .transition(.scale)
                    } else {
                        Image(systemName: "person.crop.circle.badge.plus")
                            .font(.system(size: 140, weight: .light))
                            .foregroundColor(.white.opacity(0.8))
                    }
                }
                .animation(.easeInOut, value: vm.profileImage)

                Spacer()

                // Dynamic buttons
                if vm.profileImage == nil {
                    primaryStackBeforePhoto
                } else {
                    primaryStackAfterPhoto
                }

                Spacer(minLength: 40)
            }
            .frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $showingCamera) {
            ImagePicker(source: .camera, image: $vm.profileImage)
        }
        .sheet(isPresented: $showingLibrary) {
            ImagePicker(source: .library, image: $vm.profileImage)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { path.removeLast() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                }
            }
        }
    }

    // MARK: – Button stacks
    private var primaryStackBeforePhoto: some View {
        VStack(spacing: 18) {
            ActionButton(title: "Take a Photo",
                         style: .outlined) { showingCamera = true }

            ActionButton(title: "Add from Camera Roll",
                         style: .filled) { showingLibrary = true }
        }
        .padding(.horizontal, 32)
    }

    private var primaryStackAfterPhoto: some View {
        VStack(spacing: 18) {
            ActionButton(title: "Change Photo",
                         style: .outlined) { showingLibrary = true }
                .onLongPressGesture { showingCamera = true }   // quick shortcut

            if isUploading {
                ProgressView("Uploading...")
                    .progressViewStyle(CircularProgressViewStyle())
                    .tint(.white)
            } else {
                ActionButton(title: "Next",
                             style: .filled) {
                    Task {
                        isUploading = true
                        do {
                            try await vm.writeToFirestore()
                            path.append(.voice)
                        } catch {
                            print("Failed to upload profile image: \(error)")
                        }
                        isUploading = false
                    }
                }
            }
        }
        .padding(.horizontal, 32)
    }
}

// MARK: – Reusable pill-button
fileprivate struct ActionButton: View {
    enum Style { case filled, outlined }

    let title: String
    let style: Style
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(style == .filled ? Color.white : Color.clear)
                .foregroundColor(style == .filled ? .black : .white)
                .overlay(
                    RoundedRectangle(cornerRadius: 26)
                        .stroke(Color.white, lineWidth: 2)
                )
                .cornerRadius(26)
        }
    }
}
