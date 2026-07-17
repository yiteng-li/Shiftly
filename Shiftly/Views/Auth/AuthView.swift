import SwiftUI

struct AuthView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var fullName = ""
    @State private var isSignUp = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Text("Shiftly")
                .font(.largeTitle.bold())

            Text("Staff scheduling, simplified")
                .foregroundColor(.secondary)

            VStack(spacing: 16) {
                if isSignUp {
                    TextField("Full Name", text: $fullName)
                        .textContentType(.name)
                        .autocorrectionDisabled()
                }

                TextField("Email", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .autocapitalization(.none)
                    .autocorrectionDisabled()

                SecureField("Password", text: $password)
                    .textContentType(isSignUp ? .newPassword : .password)
            }
            .textFieldStyle(.roundedBorder)

            if let error = authViewModel.error {
                Text(error)
                    .foregroundColor(.red)
                    .font(.caption)
            }

            Button(isSignUp ? "Create Account" : "Sign In") {
                Task {
                    if isSignUp {
                        await authViewModel.signUp(email: email, password: password, fullName: fullName)
                    } else {
                        await authViewModel.signIn(email: email, password: password)
                    }
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(email.isEmpty || password.isEmpty || (isSignUp && fullName.isEmpty))

            Button(isSignUp ? "Already have an account? Sign In" : "Don't have an account? Sign Up") {
                isSignUp.toggle()
            }
            .font(.caption)

            Spacer()
        }
        .padding()
        .task {
            await authViewModel.checkSession()
        }
    }
}
