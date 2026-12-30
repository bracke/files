separate (Files.Model)
procedure Apply_Sort
  (Model     : in out Window_Model;
   Field     : Files.Types.Sort_Field;
   Ascending : Boolean) is
begin
   if Model.Sort_Is_Borrowed then
      Model.Own_Sort_Field := Field;
      Model.Own_Sort_Ascending := Ascending;
      return;
   end if;
   Touch (Model);
   Model.Sort_Field_Value := Field;
   Model.Sort_Ascending   := Ascending;
   Resort_Items (Model);
end Apply_Sort;
