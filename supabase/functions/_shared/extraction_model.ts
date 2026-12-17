// Only Luna gets an explicit effort. Older overrides may reject reasoning parameters.
export function extractionModel(override: string) {
  const model = override.trim() || "gpt-6-luna";
  return model === "gpt-6-luna" ? { model, reasoning: { effort: "low" } } : { model };
}
