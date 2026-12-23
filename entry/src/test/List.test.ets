import layoutEngineTest from './LayoutEngine.test';
import workspaceServiceTest from './WorkspaceService.test';
import persistenceTest from './Persistence.test';

export default function testsuite() {
  layoutEngineTest();
  workspaceServiceTest();
  persistenceTest();
}