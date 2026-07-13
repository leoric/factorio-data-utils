--- Resistances

---@param entity data.EntityWithHealthPrototype|data.ArmorPrototype
---@param res ResTable
---@param wipe? boolean
---@param print_table? boolean
---@param copy? boolean -- deepcopy
function update_res(entity, res, wipe, print_table, copy)
  if wipe then entity.resistances = {} elseif copy then entity.resistances = table.deepcopy(entity.resistances) end
  update_properties("resistances", entity, "type", res, "res")
  if not print_table then return end
  debug_log("Complete " .. entity.name .. " res:")
  log_table(entity.resistances)
end

---@param entity data.EntityWithHealthPrototype|data.ArmorPrototype
---@param res ResTable
---@param fn? fun(v: number, m: number): number
---@param print_table? boolean
---@param copy? boolean -- deepcopy
---@param silent_prefix? boolean
function adjust_res(entity, res, fn, print_table, copy, silent_prefix)
  if not entity.resistances then
    debug_log("Error: Not adjusting resistances for " .. entity.name .. ". No resistances found!")
    return
  end
  if copy then entity.resistances = table.deepcopy(entity.resistances) end
  if not silent_prefix then debug_log("Adjusting " .. tostring(entity.name or "noname") .. " resistances:") end
  fn = fn or function(v, m) return v * m end
  for name, part in pairs(res) do
    find_adjust_values(entity.resistances, {type = name}, part, fn, name .. " " .. "res")
  end
  if not print_table then return end
  debug_log("Complete " .. entity.name .. " res:")
  log_table(entity.resistances)
end


--- Recipes

-- Could replace energy_required with update_properties calls if it's a table instead of a number (number being energy_required)
---@param recipe data.RecipePrototype|string
---@param ingr? IngrTable|ShortProdTable -- Type defaults to item. Accepts shorthand with name = number where number is amount, instead of the Partial. Set amount to 0 to remove.
---@param results? ResultTable|ShortProdTable -- Type defaults to item. Accepts shorthand with name = number where number is amount, instead of the Partial. Set amount to 0 to remove.
---@param attribs? table | number energy_required
---@param print_table? boolean
function update_recip(recipe, ingr, results, attribs, print_table)
  if not recipe then return end
  if type(recipe) == "string" then recipe = data.raw["recipe"][recipe] end
  if not recipe or type(recipe) ~= "table" then
    debug_log("Failed to get recipe!")
    return
  end

  --- type is required if it's a new entry
  ---@generic T:ProductTable|ShortProdTable
  ---@param product_table T
  ---@param prod_type "ingredients"|"results"
  ---@returns T:ProductTable
  local function complete(product_table, prod_type)
    for name, inner_table in pairs(product_table) do
      if type(inner_table) == "number" then product_table[name] = {type = "item", amount = inner_table} end
      if not product_table[name].type then product_table[name].type = "item" end -- cannot use inner_table when it can be number, even if it is changed to a table
      if product_table[name].amount == 0 then
        debug_log("Removing " .. name .. " from " .. recipe.name .. " " .. prod_type)
        filter_table(recipe[prod_type], function(prod) return prod["amount"] > 0 end, true)
        product_table[name] = nil -- remove mid loop
      end
    end
    return product_table
  end
  -- could do find_set_values here just so check_table can include type first so that type is always the first element
  -- when inserting new product {type, name, amount} instead of {name, type, amount}
  if attribs then
    if type(attribs) == "number" then
      set_attr(recipe, "energy_required", attribs, recipe.name .. " recipe")
    else
      set_attribs(recipe, attribs, recipe.name .. " recipe")
    end
  end
  if ingr then
    update_properties("ingredients", recipe, "name", complete(ingr, "ingredients"), "ingr", false,
      {unchanged = true, prefix = true})
  end
  if results then
    update_properties("results", recipe, "name", complete(results, "results"), "results", false,
      {unchanged = true, prefix = true})
  end
  if not print_table then return end
  debug_log("Complete " .. recipe.name .. " recipe:")
  log_table(recipe)
end

---@param recipe data.RecipePrototype|string
---@param ingr_mult? number
---@param res_mult? number
---@param fn? fun(v: number, m: number): number
---@param energy_required? number
---@param print_table? boolean
function adjust_recip(recipe, ingr_mult, res_mult, fn, energy_required, print_table)
  if not recipe then return end
  fn = fn or function(v, m) return v * m end
  if type(recipe) == "string" then recipe = data.raw["recipe"][recipe] end
  if not recipe or type(recipe) ~= "table" then
    debug_log("Failed to get recipe!")
    return
  end
  if energy_required then set_attr(recipe, "energy_required", energy_required, recipe.name .. " recipe") end
  if ingr_mult then
    debug_log("Adjusting " .. tostring(recipe.name) .. " ingredients:")
    for i, ingr in ipairs(recipe.ingredients) do
      adjust_attr(ingr, "amount", ingr_mult, fn, "  " .. ingr.name)
    end
  end
  if res_mult then
    debug_log("Adjusting " .. tostring(recipe.name) .. " results:")
    for i, res in ipairs(recipe.results) do adjust_attr(res, "amount", res_mult, fn, "  " .. res.name) end
  end
  if not print_table then return end
  debug_log("Complete " .. tostring(recipe.name) .. " recipe:")
  log_table(recipe)
end

---@param new_name string
---@param create {fresh:true} | {copy:ShortProto<data.RecipePrototype>}
---@param props {ingr?:IngrTable|ShortProdTable, results?:ResultTable|ShortProdTable, attribs?:table<data.RecipePrototype>|number}
---@param tech? ShortProto<data.TechnologyPrototype>
---@param print? boolean
---@returns data.RecipePrototype?
function create_recipe(new_name, create, props, tech, print)
  debug_log("Adding new " .. new_name .. " recipe" ..
    (create.copy and (" based off " .. tostring(create.copy.name or create.copy)) or ""))

  local new_recipe
  if create.copy then
    local base_recipe
    if type(create.copy) == "string" then base_recipe = data.raw["recipe"][create.copy] else base_recipe = create.copy end
    if not base_recipe then
      debug_log("Failed to get recipe! " .. (create.copy.name or create.copy) .. " for new recipe " .. new_name); return
    end
    new_recipe = table.deepcopy(base_recipe)
    new_recipe.name = new_name
  else
    new_recipe = {type = "recipe", name = new_name, enabled = false, ingredients = {}, results = {}}
  end
  ---@cast new_recipe data.RecipePrototype

  -- props
  if type(props.attribs) == "number" then props.attribs = {energy_required = props.attribs} end
  if not props.results then
    if create.copy then
      local old_result_name = new_recipe.results and new_recipe.results[1] and new_recipe.results[1].name
      if not old_result_name then
        debug_log("Failed to get old recipe result name!"); return
      end
      props.results = {[old_result_name] = {name = new_name}}
    else
      props.results = {[new_name] = 1}
    end
  end

  update_recip(new_recipe, props.ingr, props.results, props.attribs, print)
  data.extend {new_recipe}

  if not tech then return new_recipe end

  -- tech

  local base_tech
  if type(tech) == "string" then base_tech = data.raw["technology"][tech] else base_tech = tech end
  if not base_tech then
    debug_log("Failed to get tech! " .. (tech.name or tech) .. " for new recipe " .. new_name); return new_recipe
  end
  find_set_values(base_tech, {type = "unlock-recipe", recipe = new_name}, {}, tech .. " tech unlock")
  return new_recipe
end

--- Energy

---@generic T:data.Energy
---@param energy T
---@param mult number
---@return T
function mult_energy(energy, mult)
  if not energy then return nil end
  -- Shamelessly taken from Clockwork
  local capacity, unit = energy:match("([%d%.]+)(%a+)")
  return capacity * mult .. unit
end

--- Tech
