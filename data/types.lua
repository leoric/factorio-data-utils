-----
-- Settings
-----

---@alias ModSettingValue (int)|(double)|(boolean)|(string)|(Color)

---@alias Validable { valid: boolean } --Validable|LuaEntity|LuaSurface|LuaPlayer|LuaPlanet|LuaSpacePlatform|any


---@alias unit_number uint
---@alias surface_name string|"nauvis"|"vulcanus"|"fulgora"|"gleba"|"aquilo"
---@alias orientation number {min = 0, max = 1}
---@alias product_type "item"|"fluid"


-----
-- Tables
-----

---@generic P:data.Prototype
---@alias ShortProto<P> P|string

---@generic CK, CV, NK, NV
---@alias InnerTable {[CK]:CV, [NK]:NV}
---@alias OuterTable InnerTable[]

---@generic CK:string, CV:string, NK, NV, T:InnerTable
---@alias PropTable table<CV, T<NK, NV>>


-----
-- Resistances
-----

---@class (exact) PartialResistance
-- -@field type? data.DamageTypeID
---@field decrease? float
---@field percent? float

-- -@alias ResTable table<string, InnerTable<PartialResistance>>
---@alias (exact) ResTable table<data.DamageTypeID, PartialResistance>


-----
-- Recipes
-----

---@class (exact) PartialRecipeItem
---@field type? "item" -- Necessary if new entry
---@field name? data.ItemID
---@field amount? uint16
---@field ignored_by_stats? uint16

---@class (exact) PartialRecipeFluid
---@field type? "fluid" -- Necessary if new entry
---@field name? data.FluidID
---@field amount? data.FluidAmount
---@field temperature? float
---@field ignored_by_stats? uint16
---@field fluidbox_index? uint32

---@class (exact) PartialItemIngr:PartialRecipeItem

---@class (exact) PartialFluidIngr:PartialRecipeFluid
---@field probability? double
---@field fluidbox_multiplier? uint8
---@field maximum_temperature? float
---@field minimum_temperature? float

---@class (exact) PartialItemResult:PartialRecipeItem
---@field amount_min? uint16
---@field amount_max? uint16
---@field probability? double
---@field extra_count_fraction? float
---@field ignored_by_productivity? uint16
---@field show_details_in_recipe_tooltip? boolean

---@class (exact) PartialFluidResult:PartialRecipeFluid
---@field amount_min? data.FluidAmount
---@field amount_max? data.FluidAmount
---@field probability? double
---@field ignored_by_productivity? uint16
---@field show_details_in_recipe_tooltip? boolean

---@alias (exact) PartialIngredient PartialItemIngr|PartialFluidIngr|data.IngredientPrototype
---@alias (exact) PartialResult PartialRecipeItem|PartialRecipeFluid|data.ProductPrototype

-- for reference
---@type data.FluidIngredientPrototype
---@type data.ItemIngredientPrototype
---@type data.FluidProductPrototype
---@type data.ItemProductPrototype
---@type PartialItemIngr

-- Used for ingredient and result
---@alias PartialPiece PartialIngredient|PartialResult
---@alias ProductTable table<data.ItemID|data.FluidID, PartialPiece>

---@alias (exact) IngrTable table<data.ItemID|data.FluidID, PartialIngredient>
---@alias (exact) ResultTable table<data.ItemID|data.FluidID, PartialResult>
---@alias (exact) ShortProdTable table<data.ItemID|data.FluidID, number>
