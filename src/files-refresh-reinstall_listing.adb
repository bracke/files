with Files.Model.Expansion;
separate (Files.Refresh)
   procedure Reinstall_Listing
     (Model          : in out Files.Model.Window_Model;
      Items          : Files.Items.Item_Vectors.Vector;
      Signature      : Files.File_System_Types.Directory_Signature;
      Recent         : Boolean := False;
      Searched       : Files.UI_Types.Search_Scope := Files.UI_Types.Filter_Here;
      Query          : String := "";
      New_Results    : Boolean := False;
      Select_Path    : String := "";
      Select_Name    : String := "";
      Keep_Selection : Boolean := True;
      Fresh_Details  : Boolean := False;
      Owe_Thumbnails : Boolean := False;
      Show_Hidden    : Boolean;
      Error_Line     : String := "")
   is
      use type Files.UI_Types.Search_Scope;
      Previous_Selection : constant Files.Types.String_Vectors.Vector :=
        Files.Model.Selection.Selected_Paths (Model);
      --  The primary item as the info pane shows it, details and all.
      Previous_Item    : constant Files.Items.Directory_Item := Files.Model.Selection.Selected_Item (Model);
      Previous_Primary : constant Files.Types.UString := Previous_Item.Full_Path;
      Previous_Info    : constant Natural := Files.Model.Info_Pane.Info_Pane_Scroll_Lines (Model);
      Previous_Scroll  : constant Natural := Files.Model.Main_View_Scroll_Lines (Model);
      Previewing       : constant Boolean := Files.Model.Quick_Look.Is_Open (Model);
      Previewed        : constant String := Files.Model.Quick_Look.Path (Model);
      Previous_Preview : constant Files.Quick_Look.Quick_Look_Content :=
        Files.Model.Quick_Look.Content_Of (Model);
      --  The Recent view listed again keeps its place; entering it starts
      --  at the top, with nothing selected.
      Was_Recent : constant Boolean := Files.Model.Recent.In_Recent_View (Model);
      --  A new search's results, or the Recent view entered, have no place
      --  in them to keep.
      Keep_Place : constant Boolean := not New_Results and then (not Recent or else Was_Recent);
   begin
      Installed_Count := (if Installed_Count = Natural'Last then 0 else Installed_Count + 1);
      --  New results are the view now: a listing owed to the folder would
      --  only search them again.
      if New_Results then
         Files.Model.Clear_Owed_Refresh (Model);
      end if;
      if Recent then
         if Was_Recent then
            Files.Model.Replace_Recent_Items (Model, Items);
         else
            Files.Model.Navigate_Recent (Model, Items);
         end if;
      else
         if Searched = Files.UI_Types.Filter_Here then
            --  The folders open in place are listed again with the folder,
            --  so what changed in them shows; one that cannot be read
            --  closes.
            for Path of Files.Model.Expansion.Expanded_Paths (Model) loop
               declare
                  Name   : constant String := Ada.Strings.Unbounded.To_String (Path);
                  Loaded : constant Files.File_System.Directory_Load_Result :=
                    Files.File_System.Load_Directory
                      (Name, Files.Model.Expansion.Classes (Model),
                       (Files.Model.Expansion.Options (Model) with delta Show_Hidden => Show_Hidden));
               begin
                  if Loaded.Success then
                     Files.Model.Expansion.Note_Listed (Model, Name, Loaded.Items);
                  else
                     Files.Model.Expansion.Forget (Model, Name);
                  end if;
               end;
            end loop;
         else
            --  Search results are not the folder: no folder in them is open.
            Files.Model.Expansion.Forget_All (Model);
         end if;
         Files.Model.Replace_Items (Model, Items);
         if Searched = Files.UI_Types.Filter_Here then
            --  The folder's own listing: the tree shows its subfolders as
            --  they are now, a folder made here included.
            declare
               Children : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
            begin
               for Item of Items loop
                  if Files.Types."=" (Item.Kind, Files.Types.Directory_Item) then
                     Children.Append (Files.Folder_Tree.Entry_Seed'(Path => Item.Full_Path, Name => Item.Name));
                  end if;
               end loop;
               Files.Model.Tree_Panel.Note_Folder_Listed (Model, Files.Model.Current_Path (Model), Children);
            end;
            --  The folder's own listing ends any results shown; with none,
            --  the chip keeps the scope the next query searches in.
            if Files.Model.Filtering.Search_Results_Are_Active (Model) then
               Files.Model.Filtering.Clear_Search_Results (Model);
            end if;
         elsif New_Results
           or else not Files.Model.Filtering.Search_Results_Are_Active (Model)
           or else Files.Model.Filtering.Search_Scope_Of (Model) /= Searched
         then
            Files.Model.Filtering.Note_Search_Results (Model, Searched, Query);
         end if;
         --  Searched again, the items are results still, kept as the window
         --  showed them.
      end if;
      --  A path is exact (search results may list two items of one name);
      --  the name stands in when the path is gone or none was given. Either
      --  is the item the change named, so the window scrolls it into view.
      if Select_Path /= "" and then Files.Model.Selection.Select_By_Path (Model, Select_Path) then
         null;
      elsif Select_Name /= "" then
         declare
            Selected : constant Boolean := Files.Model.Selection.Select_By_Name (Model, Select_Name);
            pragma Unreferenced (Selected);
         begin
            null;
         end;
      elsif Keep_Selection and then Keep_Place then
         Files.Model.Selection.Restore (Model, Previous_Selection, To_String (Previous_Primary));
      end if;
      if Keep_Place then
         Files.Model.Set_Main_View_Scroll_Lines (Model, Previous_Scroll);
         --  The info pane on the same item keeps its scroll, and the details
         --  read for it unless they are to be read afresh.
         Files.Model.Info_Pane.Keep_Info_Pane
           (Model, Previous_Item, Previous_Info, Keep_Extra => not Fresh_Details);
         if Previewing
           and then Previewed /= ""
           and then To_String (Files.Model.Selection.Selected_Item (Model).Full_Path) = Previewed
         then
            --  Prepared afresh when the change being picked up is to it;
            --  otherwise the preview it had, image and all, comes back.
            --  A document written again is shown at the page it was at.
            declare
               Fresh : Files.Quick_Look.Quick_Look_Content :=
                 (if Files.Quick_Look.Source_Stamp_Of (Files.Model.Selection.Selected_Item (Model))
                     = Previous_Preview.Source_Stamp
                  then Previous_Preview
                  else Files.Quick_Look.Preparation.Prepare
                          (Files.Model.Selection.Selected_Item (Model), Whole => Previous_Preview.Whole));
            begin
               Fresh.Page := Previous_Preview.Page;
               Files.Model.Quick_Look.Open (Model, Fresh);
            end;
         end if;
      end if;
      Settle_Listed (Model, Items, Signature, Owe_Thumbnails, Error_Line, Show_Hidden);
   end Reinstall_Listing;
