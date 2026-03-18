Config = {}

-- ─────────────────────────────────────────────
--  GENERAL
-- ─────────────────────────────────────────────
Config.DrawDistance    = 10.0   -- metres before interaction label appears
Config.EnterDistance   = 1.5    -- metres to trigger door enter/exit
Config.MaxKeysPerHouse = 5      -- max shared keys per property

-- ─────────────────────────────────────────────
--  SHELL / INTERIOR INSTANCES
--  Each shell is an MLO interior spawned in the sky.
--  Add more entries to match your server's MLOs.
-- ─────────────────────────────────────────────
Config.Shells = {
    small  = { model = 'shell_small',  offset = vector3(0, 0, 600)  },
    medium = { model = 'shell_medium', offset = vector3(200, 0, 600) },
    large  = { model = 'shell_large',  offset = vector3(400, 0, 600) },
}

-- ─────────────────────────────────────────────
--  PROPERTIES FOR SALE
--  Each entry is a buyable house on the map.
-- ─────────────────────────────────────────────
Config.Properties = {
    ['pillbox_apt_1'] = {
        label       = 'Pillbox Apartment 1',
        price       = 150000,
        shell       = 'small',
        -- Door / interaction point (outside)
        enter = {
            coords  = vector4(372.64, -996.15, 29.28, 270.0),
            marker  = vector3(372.64, -996.15, 28.78),
        },
        -- Where player spawns inside the shell
        spawn       = vector4(0.0, 0.0, 601.0, 180.0),
        garage      = vector4(214.2, -810.3, 29.7, 339.0), -- optional
    },
    ['vinewood_house_1'] = {
        label       = 'Vinewood Hills House',
        price       = 850000,
        shell       = 'large',
        enter = {
            coords  = vector4(-674.2, 586.9, 145.1, 225.0),
            marker  = vector3(-674.2, 586.9, 144.6),
        },
        spawn       = vector4(400.0, 0.0, 601.0, 90.0),
        garage      = vector4(-677.3, 572.8, 144.9, 30.0),
    },
}

-- ─────────────────────────────────────────────
--  FURNITURE CATALOGUE
-- ─────────────────────────────────────────────
Config.Furniture = {
    { label = 'Sofa',          model = 'prop_couch_01',       price = 500  },
    { label = 'Coffee Table',  model = 'prop_table_01a',      price = 300  },
    { label = 'Bed (Double)',   model = 'prop_bed_02',         price = 1200 },
    { label = 'TV',            model = 'prop_tv_flat_01',     price = 900  },
    { label = 'Wardrobe',      model = 'prop_wardrobe_02',    price = 700  },
    { label = 'Bookshelf',     model = 'prop_shelf_01',       price = 400  },
    { label = 'Lamp',          model = 'prop_lamp_01',        price = 150  },
    { label = 'Dining Table',  model = 'prop_table_04',       price = 600  },
    { label = 'Plant (Large)', model = 'prop_plant_fern_02',  price = 200  },
    { label = 'Bath Tub',      model = 'prop_bath_towel_01',  price = 800  },
}
