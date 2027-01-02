with Files.Localization;
with Files.File_System.Picture_Copying;
with Files.Items;
with Files.Name_Parts;
separate (Files.Operations.Editing)
function Copy_Pictures
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Size     : Files.Prompts.Picture_Size;
   Format   : Picture_Target;
   Crop     : Files.Prompts.Crop_Area := (others => <>))
   return Operation_Result
is
   use type Files.Prompts.Picture_Size_Kind;
   use type Files.Prompts.Crop_Kind;

   Failed_Key : constant String := "error.picture.failed";
   Refusal    : constant Operation_Result := Creation_Refusal (Model, Failed_Key);
   Items      : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Selected_Items (Model);
   Progress   : Progressive_Undo := (Kind => Files.Undo.History.Undo_Delete_Created, Redoable => False, others => <>);
   --  The first picture no copy was made of, and why.
   Problem, Problem_Path, First_Created : Files.Types.UString;

   --  The format Item's copy gets.
   function Format_For (Item : Files.Items.Directory_Item) return Files.Images.Encoding.Picture_Format is
     (case Format is
         when To_PNG      => Files.Images.Encoding.PNG_Format,
         when To_JPEG     => Files.Images.Encoding.JPEG_Format,
         when Same_Format | No_Details =>
           (if To_String (Item.Filetype) = "image/jpeg" then Files.Images.Encoding.JPEG_Format
            else Files.Images.Encoding.PNG_Format));

   --  Whether Item is a picture, and not one already in the format wanted.
   function Is_Wanted (Item : Files.Items.Directory_Item) return Boolean is
     (Files.File_Types.Is_Picture (To_String (Item.Filetype))
      and then
        (case Format is
            when Same_Format => True,
            when No_Details  => To_String (Item.Filetype) in "image/jpeg" | "image/png",
            when To_PNG      => To_String (Item.Filetype) /= "image/png",
            when To_JPEG     => To_String (Item.Filetype) /= "image/jpeg"));

   procedure Copy (Item : Files.Items.Directory_Item) is
      use type Files.Images.Encoding.Picture_Format;
      Source    : constant String := To_String (Item.Full_Path);
      Directory : constant String := Files.IO.Fs_Primitives.Parent_Directory (Source);
      Kind      : constant Files.Images.Encoding.Picture_Format := Format_For (Item);
      Extension : constant String := (if Kind = Files.Images.Encoding.PNG_Format then "png" else "jpg");
      Stage     : constant String := Files.Jobs.Context.Create_Stage (Directory);
      Staged    : constant String := Hostkit.Fs.Join (Stage, "picture." & Extension);
      Width, Height : Natural := 0;
      Identity, Revision : Files.Types.UString;
      Made      : Files.File_System.Mutation_Result :=
        (if Format = No_Details then Files.File_System.Picture_Copying.Copy_Without_Details (Source, Staged)
         else Files.File_System.Picture_Copying.Copy_Picture (Source, Staged, Crop, Size, Kind, Width, Height));
   begin
      if Made.Success then
         declare
            function Plain (Value : Natural) return String is (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both));
            --  "photo (1920x1080).jpg" beside "photo.jpg".
            Target : constant String :=
              Hostkit.Fs.Join
                (Directory,
                 Files.File_System.First_Free_Leaf
                   (Directory,
                    Files.Name_Parts.Name_Stem (To_String (Item.Name), False)
                    & (if Format = No_Details then " (" & Files.Localization.Text ("name.no_details") & ")"
                       elsif Size.Kind = Files.Prompts.No_Size and then Crop.Kind = Files.Prompts.No_Crop then ""
                       else " (" & Plain (Width) & "x" & Plain (Height) & ")"),
                    Extension, Files.Leaf_Names.Numbered_Marker'Access, First => 0));
         begin
            if Publish_Staged (Staged, Target, Identity, Revision) then
               Append_Created
                 (Model, Progress,
                  (From          => To_Unbounded_String (Target),
                   Identity      => Identity,
                   Tree_Revision => Revision,
                   others        => <>));
               if Length (First_Created) = 0 then
                  First_Created := To_Unbounded_String (Target);
               end if;
            else
               Made := (Success => False, Error_Key => To_Unbounded_String (Failed_Key));
            end if;
         end;
      end if;
      if not Made.Success and then Length (Problem) = 0 then
         Problem := Made.Error_Key;
         Problem_Path := Item.Full_Path;
      end if;
      Discard_Stage (Stage);
   exception
      when others =>
         Discard_Stage (Stage);
         raise;
   end Copy;
begin
   if Refusal.Status /= Operation_Success then
      return Refusal;
   end if;
   for Item of Items loop
      exit when Files.Jobs.Context.Cancelled;
      if Is_Wanted (Item) then
         Copy (Item);
      end if;
   end loop;

   if Length (First_Created) = 0 then
      return
        Failed
          (Model,
           (if Length (Problem) > 0 then To_String (Problem)
            elsif Files.Jobs.Context.Cancelled then Failed_Key
            else "error.picture.nothing"),
           To_String (Problem_Path));
   end if;
   declare
      Notice : constant String := Undo_Notice (Finish_Undo (Model, Progress));
   begin
      if Length (Problem) > 0 then
         --  Those made are shown, with what went wrong with another.
         Reload_With_Error (Model, Settings, To_String (Problem), To_String (Problem_Path), Notice_Key => Notice);
         return Make_Result (Operation_Failed, To_String (Problem), To_String (Problem_Path));
      end if;
      return Reload_Saying (Model, Settings, Notice, Select_Path => To_String (First_Created));
   end;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.Operations");
      Finish_Failed_Undo (Model, Progress);
      return Batch_Failed
        (Model, Settings, Failed_Key, Files.Model.Current_Path (Model),
         Wrote_Some => not Progress.Items.Is_Empty);
end Copy_Pictures;
