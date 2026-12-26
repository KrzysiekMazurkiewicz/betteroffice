bun run build >/dev/null 2>&1
bun test --isolate packages/docx-react/src/components/dialogs/TablePropertiesDialog.test.tsx 2>&1 | tail -60
