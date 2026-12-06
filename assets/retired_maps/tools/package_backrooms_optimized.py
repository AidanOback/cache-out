"""Package the edit-time assembler and its geometry data as a local Roblox model."""
import xml.etree.ElementTree as ET
from pathlib import Path
root_path=Path('C:/Users/Aidan/Desktop/Cache Out');out=root_path/'assets/Backrooms_Optimized'
root=ET.Element('roblox',version='4')
model=ET.SubElement(root,'Item',{'class':'Model','referent':'BackroomsImportKit'})
props=ET.SubElement(model,'Properties');ET.SubElement(props,'string',name='Name').text='BackroomsImportKit'
module=ET.SubElement(model,'Item',{'class':'ModuleScript','referent':'Assembler'});props=ET.SubElement(module,'Properties')
ET.SubElement(props,'string',name='Name').text='Assemble'
ET.SubElement(props,'ProtectedString',name='Source').text=(root_path/'tools/assemble_backrooms_optimized.luau').read_text()
data=ET.SubElement(model,'Item',{'class':'StringValue','referent':'Geometry'});props=ET.SubElement(data,'Properties')
ET.SubElement(props,'string',name='Name').text='Geometry'
ET.SubElement(props,'string',name='Value').text=(out/'geometry.json').read_text()
ET.ElementTree(root).write(out/'BackroomsImportKit.rbxmx',encoding='utf-8',xml_declaration=True)
