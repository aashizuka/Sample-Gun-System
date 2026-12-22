# Sample Gun System

A modular, tag-driven gun framework for Roblox. It isn't a script for one gun: any Tool tagged `Gun` gets the same behavior, configured through its own attributes.

## Features
- **Reusable setup:** CollectionService registers current and newly added guns
- **Per-weapon stats:** `FireRate`, `BulletDamage`, `BulletRange`, `Penetration`, `MagazineSize`, `Ammo`, `StockAmmo`, `ReloadTime`
- **Hit detection:** body part damage multipliers for both R6 and R15
- **Penetration:** bullets pass through targets with damage falloff
- **Ammo and reloading:** magazine and reserve tracking, with reload cancel on unequip
- **Client and server:** the client sends aim data, while the server handles raycasts and damage
- **Effects:** tracers can be disabled or drawn on the server or the shooter's client

## Usage
1. Put an UnreliableRemoteEvent named `Bridge` inside the module.
2. Call `GunModule.Init()` from both a server Script and a LocalScript.
3. Tag a Tool with `Gun`, give it a `Handle` or `Muzzle`, and set its attributes.
