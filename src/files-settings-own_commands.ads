--  The user's own commands, run on the selected items: reading one that was
--  typed, keeping and forgetting one. No two have the same name.
package Files.Settings.Own_Commands is

   --  How many a menu shows, each with a command of its own a key can be
   --  given (Files.Commands.Own_Command_Id); the others are in the prompt.
   Most_In_Menu : constant := 5;

   --  A command as it is typed: "Name = program %F", or its line alone,
   --  which is then its name too.
   --
   --  @param Text What was typed.
   --  @return The command; without a line when nothing was.
   function Typed (Text : String) return Own_Command;

   --  A command's line as a desktop entry's Exec value, in which a backslash
   --  makes the character after it literal: where paths are written with one,
   --  those of the line are doubled, so that C:\Tools\run.exe stays itself.
   --
   --  @param Line The command's line, as it was typed.
   --  @param Separator What the host separates a path's folders by.
   --  @return The Exec value.
   function Exec_Of (Line : String; Separator : Character) return String;

   --  Whether Item can be kept: it has a name and a line, on one line each.
   --
   --  @param Item The command.
   --  @return True when Keep keeps it.
   function Is_Valid (Item : Own_Command) return Boolean;

   --  Keep Item, in place of the one with its name when there is one. One
   --  that is not valid is not kept.
   --
   --  @param Settings Settings to update.
   --  @param Item The command.
   procedure Keep (Settings : in out Settings_Model; Item : Own_Command);

   --  Keep a command no longer; nothing when there is none of the name.
   --
   --  @param Settings Settings to update.
   --  @param Name The command's name.
   procedure Forget (Settings : in out Settings_Model; Name : String);

private

   --  @param Settings Settings to look in.
   --  @param Name A command's name.
   --  @return Its place in Settings.Commands; 0 when none has that name.
   function Index_Of (Settings : Settings_Model; Name : String) return Natural;

end Files.Settings.Own_Commands;
