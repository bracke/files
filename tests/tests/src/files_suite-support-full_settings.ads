with Files.Settings;

--  Settings at the settings file's bound, built in one parse of their text
--  instead of one edit at a time (each edit searches every stored path, and
--  each loadability check parses the whole file: growing settings to the
--  bound that way took minutes on a slow runner).
package Files_Suite.Support.Full_Settings is

   --  Which kind of entry fills the file.
   type Entry_Kind is
     (Gray_Labels,
      --  A gray label per path, as Path_References.Testing.Set_Label stores it.
      Favorites
      --  A favorite per path, as Path_References.Toggle_Favorite_Path stores it.
     );

   --  Base with Count more entries of Kind, at Prefix & N'Image for N in
   --  1 .. Count (the spelling the tests' own loops used), read from Base's
   --  text and theirs in one parse. Asserts the result loads as a save
   --  writes it.
   --
   --  @param Base Settings the entries are added to.
   --  @param Kind Which entries to add.
   --  @param Count How many to add.
   --  @param Prefix The entries' paths before their number.
   --  @return Base with the entries, as a load of that file reads it.
   function With_Entries
     (Base   : Files.Settings.Settings_Model;
      Kind   : Entry_Kind;
      Count  : Natural;
      Prefix : String) return Files.Settings.Settings_Model;

   --  The most entries of Kind With_Entries can add to Base with the file
   --  still loading as a save writes it (its To_Text parses): a binary
   --  search over whether each does. Asserts
   --  the file has a bound below 100_000 entries.
   --
   --  @param Base Settings the entries would be added to.
   --  @param Kind Which entries.
   --  @param Prefix The entries' paths before their number.
   --  @return The largest Count whose settings load.
   function Most_Entries
     (Base   : Files.Settings.Settings_Model;
      Kind   : Entry_Kind;
      Prefix : String) return Natural;

   --  Base filled to the bound: With_Entries of Most_Entries entries. One
   --  more entry of Kind would not load (asserted), whatever entries of
   --  that kind Base already holds.
   --
   --  @param Base Settings the entries are added to.
   --  @param Kind Which entries to add.
   --  @param Prefix The entries' paths before their number.
   --  @return Base, full but loadable.
   function Full
     (Base   : Files.Settings.Settings_Model;
      Kind   : Entry_Kind;
      Prefix : String) return Files.Settings.Settings_Model;

end Files_Suite.Support.Full_Settings;
