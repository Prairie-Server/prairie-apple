#!/usr/bin/env python3
"""Self-test for check-button-icons.py: what it reports and what it leaves alone."""

import importlib.util
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("check_button_icons", Path(__file__).with_name("check-button-icons.py"))
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


def names(lang, *sources):
    """The name of each button reported in these files."""
    files = {f"app/File{i}{lang.ext}": source for i, source in enumerate(sources)}
    return [name for _, _, name, _ in check.scan(lang, files)]


class KotlinTest(unittest.TestCase):
    def test_text_button(self):
        self.assertEqual(names(check.Kotlin, 'TextButton(onClick = save) { Text("Save") }'), ["TextButton"])
        self.assertEqual(
            names(check.Kotlin, 'TextButton(onClick = save) { Icon(Icons.Filled.Save, null); Text("Save") }'), []
        )

    def test_wrapper_that_cannot_show_an_icon(self):
        wrapper = "@Composable fun SaveButton(label: String, onClick: () -> Unit) { Box(Modifier.clickable(onClick = onClick)) { Text(label) } }"
        self.assertEqual(names(check.Kotlin, wrapper), ["SaveButton"])

    def test_required_icon_covers_callers(self):
        wrapper = "@Composable fun BigButton(label: String, icon: ImageVector, onClick: () -> Unit) { Icon(icon, null); Text(label) }"
        self.assertEqual(names(check.Kotlin, wrapper, 'BigButton("Save", Icons.Filled.Save) {}'), [])

    def test_optional_icon_has_to_be_passed(self):
        wrapper = "@Composable fun BigButton(label: String, icon: ImageVector? = null, onClick: () -> Unit) { icon?.let { Icon(it, null) }; Text(label) }"
        self.assertEqual(names(check.Kotlin, wrapper, 'fun a() { BigButton("Save", onClick = save) }'), ["BigButton"])
        self.assertEqual(
            names(check.Kotlin, wrapper, 'fun a() { BigButton("Save", icon = null, onClick = save) }'), ["BigButton"]
        )
        self.assertEqual(
            names(check.Kotlin, wrapper, 'fun a() { BigButton("Save", icon = Icons.Filled.Save, onClick = save) }'), []
        )

    def test_comments_and_strings_are_not_code(self):
        self.assertEqual(names(check.Kotlin, '// TextButton(onClick = a) { Text("x") }\nval a = "Button(Text(1))"'), [])
        self.assertEqual(
            names(check.Kotlin, 'TextButton(onClick = a) { /* Icon(x) */ Text("Icon(y)") }'), ["TextButton"]
        )

    def test_icon_has_to_stay(self):
        button = "TextButton(onClick = a) { %s }"
        self.assertEqual(names(check.Kotlin, button % 'if (showIcon) Icon(x, null)\nText("Save")'), ["TextButton"])
        self.assertEqual(
            names(check.Kotlin, button % 'if (busy) { Text("Saving") } else { Icon(x, null); Text("Save") }'),
            ["TextButton"],
        )
        self.assertEqual(
            names(check.Kotlin, button % 'if (busy) { CircularProgressIndicator() } else { Icon(x, null) }\nText("Save")'),
            [],
        )

    def test_spinner_drawn_by_the_button(self):
        button = 'TextButton(onClick = a, isLoading = %s) { if (busy) { Text("Saving") } else { Icon(x, null); Text("Save") } }'
        self.assertEqual(names(check.Kotlin, button % "busy"), [])
        self.assertEqual(names(check.Kotlin, button % "other"), ["TextButton"])
        negated = 'TextButton(onClick = a, isLoading = busy) { if (!busy) Icon(x, null)\nText("Save") }'
        self.assertEqual(names(check.Kotlin, negated), [])


class SwiftTest(unittest.TestCase):
    def test_text_button(self):
        self.assertEqual(names(check.Swift, 'Button("Save") { save() }'), ["Button"])
        self.assertEqual(names(check.Swift, 'Button { save() } label: { Text("Save") }'), ["Button"])
        self.assertEqual(names(check.Swift, 'Button("Save", systemImage: "checkmark") { save() }'), [])
        self.assertEqual(names(check.Swift, 'Button { save() } label: { Label("Save", systemImage: "checkmark") }'), [])

    def test_icon_only_and_cards(self):
        self.assertEqual(names(check.Swift, 'Button { a() } label: { Image(systemName: "xmark") }'), [])
        self.assertEqual(names(check.Swift, "Button { a() } label: { VStack { Text(title); Text(subtitle) } }"), [])

    def test_alert_actions_are_left_out(self):
        self.assertEqual(names(check.Swift, 'view.alert("Sure?", isPresented: $on) { Button("Delete") { a() } }'), [])
        self.assertEqual(names(check.Swift, 'view.sheet(isPresented: $on) { Button("Delete") { a() } }'), ["Button"])

    def test_label_built_by_a_helper_view(self):
        source = "struct A: View { var body: some View { Button { a() } label: { content } }\n private var content: some View { %s } }"
        self.assertEqual(names(check.Swift, source % "Text(title)"), ["Button"])
        self.assertEqual(names(check.Swift, source % 'HStack { Image(systemName: "play"); Text(title) }'), [])

    def test_number_readout(self):
        self.assertEqual(names(check.Swift, "Button { toggle() } label: { Text(time).monospacedDigit() }"), [])

    def test_neighbour_modifiers_do_not_exempt(self):
        source = "Button { a() } label: { Text(title) }\nImage(name).accessibilityHidden(true)"
        self.assertEqual(names(check.Swift, source), ["Button"])

    def test_title_only_label(self):
        label = 'Label("Save", systemImage: "folder").labelStyle(%s)'
        button = "Button { a() } label: { %s }"
        self.assertEqual(names(check.Swift, button % (label % ".titleOnly")), ["Button"])
        self.assertEqual(names(check.Swift, button % (label % ".titleAndIcon")), [])

    def test_helper_of_a_helper(self):
        source = "struct A: View { var body: some View { Button { a() } label: { outer } }\n private var outer: some View { inner }\n private var inner: some View { %s } }"
        self.assertEqual(names(check.Swift, source % "Text(title)"), ["Button"])
        self.assertEqual(names(check.Swift, source % 'Label(title, systemImage: "play")'), [])

    def test_action_code_is_not_an_icon(self):
        self.assertEqual(names(check.Swift, 'Button(action: { iconCache.clear() }) { Text("Save") }'), ["Button"])

    def test_icon_in_one_branch(self):
        button = "Button { a() } label: { %s }"
        self.assertEqual(
            names(check.Swift, button % 'if showIcon { Image(systemName: "play") }\nText(title)'), ["Button"]
        )
        self.assertEqual(names(check.Swift, button % "if busy { Text(wait) } else { Text(title) }"), ["Button"])

    def test_neighbour_selection_does_not_exempt(self):
        self.assertEqual(names(check.Swift, 'Button("Save") { save() }\nRow(isSelected: true)'), ["Button"])

    def test_checkmark_option_row(self):
        button = "Button { pick() } label: { %s }"
        for label in (
            'HStack { Text(title); if on { Image(systemName: "checkmark") } }',
            'if on { Label(title, systemImage: "checkmark") } else { Text(title) }',
            'Text(title)\nif on { Image(systemName: "checkmark") } else { clearCheckmark }',
        ):
            with self.subTest(label):
                self.assertEqual(names(check.Swift, button % label), [])
        copied = 'if copied { Label("Copied", systemImage: "checkmark") } else { Text("Copy") }'
        self.assertEqual(names(check.Swift, button % copied), ["Button"])

    def test_spinner_drawn_by_the_style(self):
        button = 'Button { a() } label: { if busy { Text(wait) } else { Label(title, systemImage: "play") } }'
        self.assertEqual(names(check.Swift, button), ["Button"])
        self.assertEqual(names(check.Swift, button + "\n.buttonStyle(.marquee(.primary, isLoading: busy))"), [])

    def test_card_and_keypad_styles(self):
        button = "Button { a() } label: { Text(title) }.buttonStyle(%s())"
        self.assertEqual(names(check.Swift, button % "TVCardOutlineButtonStyle"), [])
        self.assertEqual(names(check.Swift, button % "NumberPadButtonStyle"), [])
        self.assertEqual(names(check.Swift, button % "PlainButtonStyle"), ["Button"])


class DartTest(unittest.TestCase):
    def test_text_button(self):
        self.assertEqual(names(check.Dart, "TextButton(onPressed: a, child: Text('Save'))"), ["TextButton"])
        self.assertEqual(
            names(check.Dart, "TextButton.icon(onPressed: a, icon: Icon(Icons.save), label: Text('Save'))"), []
        )

    def test_keypad_key(self):
        key = (
            "class %s extends StatelessWidget { final VoidCallback onPressed;"
            " Widget build(c) => TextButton(onPressed: onPressed, child: Text(character)); }"
        )
        self.assertEqual(names(check.Dart, key % "_KeypadButton"), [])
        self.assertNotEqual(names(check.Dart, key % "_SaveButton"), [])

    def test_null_icon(self):
        self.assertEqual(
            names(check.Dart, "TextButton.icon(onPressed: a, icon: null, label: Text('Save'))"), ["TextButton.icon"]
        )

    def test_selection_control(self):
        self.assertEqual(
            names(check.Dart, "Semantics(selected: on, child: OutlinedButton(onPressed: a, child: Text('TV')))"), []
        )
        self.assertEqual(
            names(check.Dart, "Semantics(button: true, child: OutlinedButton(onPressed: a, child: Text('TV')))"),
            ["OutlinedButton"],
        )


if __name__ == "__main__":
    unittest.main()
