import SwiftUI
import UIKit

struct SelectAllTextField: UIViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var keyboardType: UIKeyboardType
    var returnKeyType: UIReturnKeyType
    var isFocused: Bool?
    var selectAllOnFocus: Bool
    var selectAllTrigger: Int = 0
    var onReturn: () -> Void
    var onBeginEditing: () -> Void

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField()
        textField.delegate = context.coordinator
        textField.font = UIFont.systemFont(ofSize: 18, weight: .bold)
        textField.keyboardType = keyboardType
        textField.returnKeyType = returnKeyType
        textField.autocorrectionType = .no
        textField.placeholder = placeholder
        textField.adjustsFontSizeToFitWidth = true
        textField.minimumFontSize = 11
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField.addTarget(context.coordinator, action: #selector(Coordinator.textChanged), for: .editingChanged)
        return textField
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        context.coordinator.parent = self
        if uiView.text != text {
            uiView.text = text
        }
        uiView.returnKeyType = returnKeyType

        if isFocused == true {
            let shouldForceSelectAll = selectAllTrigger != context.coordinator.lastSelectAllTrigger
            if shouldForceSelectAll {
                context.coordinator.lastSelectAllTrigger = selectAllTrigger
            }
            if !uiView.isFirstResponder, uiView.window != nil {
                uiView.becomeFirstResponder()
                if selectAllOnFocus || shouldForceSelectAll {
                    DispatchQueue.main.async {
                        uiView.selectAll(nil)
                    }
                }
            } else if uiView.isFirstResponder, shouldForceSelectAll {
                DispatchQueue.main.async {
                    uiView.selectAll(nil)
                }
            }
        } else if isFocused == false, uiView.isFirstResponder {
            uiView.resignFirstResponder()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: SelectAllTextField
        var lastSelectAllTrigger: Int

        init(parent: SelectAllTextField) {
            self.parent = parent
            self.lastSelectAllTrigger = parent.selectAllTrigger
        }

        @objc func textChanged(_ sender: UITextField) {
            parent.text = sender.text ?? ""
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            parent.onBeginEditing()
            if parent.selectAllOnFocus {
                DispatchQueue.main.async {
                    textField.selectAll(nil)
                }
            }
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            parent.onReturn()
            return true
        }
    }
}
