import * as T from 'three';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';

const views=[
 ['Översikt',[43,64,96],[0,2,6]],
 ['Fontänen',[-6,3.8,27],[0,2,6]],
 ['Butikerna',[-3.4,2.25,12],[-3.4,2.46,-7]],
 ['Färghandeln',[-5,4.6,-.7],[33,4,1]],
 ['Uteserveringen',[-9,3.1,10],[-10,3.4,27]]
];
const status=document.querySelector('output');
const renderer=new T.WebGLRenderer({antialias:true});
document.body.prepend(renderer.domElement);
renderer.shadowMap.enabled=true;
renderer.shadowMap.type=T.PCFSoftShadowMap;
const world=new T.Scene();
world.background=new T.Color(0xd7e3e3);
const camera=new T.PerspectiveCamera(42,1,.08,500);
const controls=new OrbitControls(camera,renderer.domElement);
controls.maxPolarAngle=Math.PI*.499;
controls.maxDistance=160;
controls.minDistance=1.2;
const sun=new T.DirectionalLight(0xffeed2,2.38);
sun.position.set(-32,53,35);
sun.castShadow=true;
Object.assign(sun.shadow.camera,{left:-52,right:52,top:52,bottom:-52,near:1,far:150});
sun.shadow.mapSize.set(2048,2048);
sun.shadow.normalBias=.036;
world.add(sun,new T.HemisphereLight(0xf4faff,0xd7be99,1.94));
function draw(){renderer.render(world,camera)}
function resize(){
 renderer.setPixelRatio(Math.min(window.devicePixelRatio,2));
 renderer.setSize(innerWidth,innerHeight);
 camera.aspect=innerWidth/innerHeight;
 camera.fov=camera.aspect<1?75:42;
 camera.updateProjectionMatrix();
 draw();
}
function select(i){
 const [,from,to]=views[i];
 camera.position.fromArray(from);
 controls.target.fromArray(to);
 if(camera.aspect<1)camera.position.sub(controls.target).multiplyScalar(Math.max(1,.82/camera.aspect)).add(controls.target);
 controls.update();
 document.querySelectorAll('button').forEach((el,j)=>el.setAttribute('aria-pressed',String(i===j)));
 draw();
}
views.forEach(([label],i)=>{
 const btn=document.createElement('button');
 btn.textContent=label;
 btn.onclick=()=>select(i);
 document.querySelector('nav').append(btn);
});
window.addEventListener('keydown',e=>{if(/^[1-5]$/.test(e.key))select(+e.key-1)});
window.addEventListener('resize',resize);
controls.addEventListener('change',draw);
resize();
select(0);
const toggle=document.querySelector('input');
const loader=new GLTFLoader();
async function load(id){
 const bytes=Uint8Array.from(atob(document.getElementById(id).textContent),c=>c.charCodeAt(0));
 const {scene}=await loader.parseAsync(bytes.buffer,'');
 scene.traverse(o=>{if(o.isMesh){o.castShadow=o.receiveShadow=true;}});
 world.add(scene);
 return scene;
}
Promise.all([load('asset'),load('extra')]).then(([,extra])=>{
 toggle.disabled=false;
 toggle.checked=false;
 function update(){
   extra.visible=toggle.checked;
   status.textContent=extra.visible?'Spelvariant · Pizzerian, frisören och bankomaten har fiktiva lägen':'Fotobaserad tolkning · Dra för att rotera · Skrolla för att zooma';
   draw();
 }
 toggle.onchange=()=>{update();select(2)};
 update();
}).catch(()=>{status.textContent='Kunde inte läsa 3D-filerna.'});
