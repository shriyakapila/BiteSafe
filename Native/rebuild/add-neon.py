import re,subprocess
from pathlib import Path
root=Path.cwd()
for sdk in ['iphoneos','iphonesimulator']:
 flags=(root/f'tess-{sdk}/CMakeFiles/libtesseract.dir/flags.make').read_text()
 def var(n):return re.search('^'+n+' = (.*)$',flags,re.M)[1].split()
 objects=[]
 for n in ['dotproductneon','intsimdmatrixneon']:
  obj=Path('lib')/sdk/(n+'.o');objects.append(str(obj));subprocess.run(['xcrun','-sdk',sdk,'clang++',*var('CXX_FLAGS'),*var('CXX_DEFINES'),*var('CXX_INCLUDES'),'-c',str(root/'tesseract-5.5.0/src/arch'/(n+'.cpp')),'-o',str(obj)],check=True)
 subprocess.run(['xcrun','libtool','-static','-no_warning_for_no_symbols','-o',f'lib/{sdk}/fixed.a',f'lib/{sdk}/libBiteSafeOCR.a',*objects],check=True)
 import shutil
 shutil.move(f'lib/{sdk}/fixed.a',f'lib/{sdk}/libBiteSafeOCR.a')
