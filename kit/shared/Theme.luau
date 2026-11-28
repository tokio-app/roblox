--!strict
-- Tokio's look, from the app's tokens (../tokio/src/ui/styles/tokens.css).

return {
	ink = Color3.fromHex("#121212"), -- --background-primary
	panel = Color3.fromHex("#18181b"), -- --background-tertiary
	field = Color3.fromHex("#1e1e1e"), -- --background-secondary
	iron = Color3.fromHex("#3f3f46"), -- --background-secondary-hover
	border = Color3.fromHex("#27272a"),
	rose = Color3.fromHex("#f43f5e"), -- --accent-primary: focus, lines
	roseStrong = Color3.fromHex("#e11d48"), -- behind text, like a primary button
	roseStrongHover = Color3.fromHex("#be123c"),
	paper = Color3.fromHex("#f1f5f9"), -- --font-primary
	secondary = Color3.fromHex("#a1a1aa"), -- --font-secondary
	radiusControl = UDim.new(0, 6), -- --radius-md
	radiusPanel = UDim.new(0, 8), -- --radius-lg
	-- Archivo isn't one of Roblox's fonts: Builder Sans is the closest built-in one.
	font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Regular),
	fontMedium = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
	fontTitle = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold),
	fontMono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold),
}
