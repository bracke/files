with Files.Extra_Info;
--  The info pane: whether it is open, its scroll, and the selected item's
--  extra details it shows.
package Files.Model.Info_Pane is

   --  Toggle info-pane visibility.
   --
   --  @param Model Model to update.
   procedure Toggle_Info_Pane
     (Model : in out Window_Model);

   --  Return whether the info pane is open.
   --
   --  @param Model Model to inspect.
   --  @return True when info pane is open.
   function Info_Pane_Is_Open
     (Model : Window_Model)
      return Boolean;

   --  Return whether the selected item's "extra info" (folder child count,
   --  document counts, symlink target) is wanted and not computed yet: the info
   --  pane is open, no paste or listing is in flight, and the value is not
   --  cached. Files.Refresh.Ensure_Selected_Item_Extra computes it.
   --
   --  @param Model Model to inspect.
   --  @return True when the selected item's extra info should be computed.
   function Selected_Item_Needs_Extra
     (Model : Window_Model)
      return Boolean;

   --  Cache the selected item's computed extra info. A no-op unless
   --  Selected_Item_Needs_Extra holds.
   --
   --  @param Model Model whose selected item is updated in place.
   --  @param Extra The extra info (No_Info when there is nothing to show).
   procedure Set_Selected_Item_Extra
     (Model : in out Window_Model;
      Extra : Files.Extra_Info.Info);

   --  Ask for the single selected file's SHA-256, opening the pane if it is
   --  closed; Files.Application reads it (Checksum_Wanted, Set_Checksum).
   --
   --  @param Model Model to update.
   --  @param Expected The checksum the file should have
   --    (Files.Prompts.Checksum_Digits), whose kind is read then; "" for none.
   procedure Request_Checksum (Model : in out Window_Model; Expected : String := "");

   --  @param Model Model to inspect.
   --  @return The checksum the file last asked for should have; "" for none.
   function Checksum_Expected (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return The file whose checksum is asked for and not read yet; "" for
   --    none.
   function Checksum_Wanted (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return The file last asked for, as it was listed then.
   function Checksum_Item (Model : Window_Model) return Files.Items.Directory_Item;

   --  Record Path's checksum, read or not: a no-op unless it is the one
   --  asked for.
   --
   --  @param Model Model to update.
   --  @param Path The file read.
   --  @param Read Whether it was read.
   --  @param Hex Its SHA-256 when Read.
   procedure Set_Checksum (Model : in out Window_Model; Path : String; Read : Boolean; Hex : String);

   --  The checksum the pane shows for Item: one asked for at another size or
   --  modification time was of the file before it changed, and is not its.
   --
   --  @param Model Model to inspect.
   --  @param Item The item shown, as listed.
   --  @param State Checksum_None when none was asked for it as it is now.
   --  @param Hex The digits when Checksum_Ready.
   procedure Checksum_For
     (Model : Window_Model;
      Item  : Files.Items.Directory_Item;
      State : out Checksum_State;
      Hex   : out UString);

   --  Scroll the info pane by logical text lines.
   --
   --  @param Model Model to update.
   --  @param Lines Positive values scroll down; negative values scroll up.
   procedure Scroll_Info_Pane
     (Model : in out Window_Model;
      Lines : Integer);

   --  Return the current info-pane scroll offset in logical text lines.
   --
   --  @param Model Model to inspect.
   --  @return Non-negative info-pane scroll offset.
   function Info_Pane_Scroll_Lines
     (Model : Window_Model)
      return Natural;

   --  Set the info-pane scroll offset directly (clamped externally by the
   --  renderer at draw time). Used by scrollbar drag-to-scroll.
   --
   --  @param Model Model to update.
   --  @param Lines New info-pane scroll offset in logical text lines.
   procedure Set_Info_Pane_Scroll_Lines
     (Model : in out Window_Model;
      Lines : Natural);

   --  After a refresh relisted the folder in view (which resets the info
   --  pane): when the primary selection is still the item at Previous's
   --  path, give the pane back its scroll (the renderer clamps it to the
   --  pane), and -- with Keep_Extra, when the item's kind, type, size and
   --  modification time are unchanged -- the extra details already read for
   --  it, rather than dropping them and reading them again.
   --
   --  @param Model Model refreshed.
   --  @param Previous The primary selected item before the refresh.
   --  @param Scroll The info pane's scroll before the refresh.
   --  @param Keep_Extra Whether details read before may still hold (False
   --    when what they depend on besides the item, such as the hidden-files
   --    setting, may have changed).
   procedure Keep_Info_Pane
     (Model      : in out Window_Model;
      Previous   : Files.Items.Directory_Item;
      Scroll     : Natural;
      Keep_Extra : Boolean);

end Files.Model.Info_Pane;
